import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { authorizeSuperAdmin } from "../_shared/auth.ts";
import { corsHeaders, json } from "../_shared/http.ts";
import { sendSubAdminEmail } from "./emails.ts";

/**
 * manage-subadmin
 *
 * Creates and manages sub-admin accounts (public.users.role = SUBADMIN). Only a
 * signed-in super admin (ADMIN) may call it. See
 * documentation/admin_roles_and_permissions.md.
 *
 * Body: { "action": <action>, ...fields }
 *
 *   create      { email, password, name, admin_role_id, phone_code?, phone? }
 *   update      { user_id, name?, email?, admin_role_id?, phone_code?, phone?, password? }
 *   deactivate  { user_id }   status BLOCKED + the login is banned
 *   reactivate  { user_id }   status ACTIVE + the ban is lifted
 *   delete      { user_id }   status DELETED, the login is removed, the row stays
 *
 * Every action only touches accounts whose role is SUBADMIN.
 *
 * Emails (best effort, reported as `email_sent`): create sends the sign-in email
 * and password, update sends the new role and/or password, delete says the
 * access was removed.
 */

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const MIN_PASSWORD_LENGTH = 8;
/** Supabase has no "forever": about 100 years. */
const BAN_FOREVER = "876000h";

class HttpError extends Error {
  constructor(message: string, readonly status = 400) {
    super(message);
  }
}

type Admin = ReturnType<typeof createClient>;
// deno-lint-ignore no-explicit-any
type Body = Record<string, any>;

function text(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function requireUuid(value: unknown, field: string): string {
  const id = text(value);
  if (!UUID_PATTERN.test(id)) throw new HttpError(`Field '${field}' must be a valid UUID.`);
  return id;
}

function requirePassword(value: unknown): string {
  const password = typeof value === "string" ? value : "";
  if (password.length < MIN_PASSWORD_LENGTH) {
    throw new HttpError(`Password must be at least ${MIN_PASSWORD_LENGTH} characters.`);
  }
  return password;
}

async function requireRoleExists(admin: Admin, roleId: string): Promise<string> {
  const { data, error } = await admin.from("admin_roles").select("id, name").eq("id", roleId).maybeSingle();
  if (error) throw new Error(error.message);
  if (!data) throw new HttpError("The selected role does not exist.", 404);
  return data.name as string;
}

/** Loads the account and makes sure it is a live sub-admin. */
async function requireSubAdmin(admin: Admin, userId: string) {
  const { data, error } = await admin
    .from("users")
    .select("id, role, status, name, email, admin_role_id")
    .eq("id", userId)
    .maybeSingle();
  if (error) throw new Error(error.message);
  if (!data || data.role !== "SUBADMIN" || data.status === "DELETED") {
    throw new HttpError("Sub-admin not found.", 404);
  }
  return data as {
    id: string;
    role: string;
    status: string;
    name: string | null;
    email: string | null;
    admin_role_id: string | null;
  };
}

async function createSubAdmin(admin: Admin, body: Body) {
  const email = text(body.email).toLowerCase();
  const name = text(body.name);
  const password = requirePassword(body.password);
  const roleId = requireUuid(body.admin_role_id, "admin_role_id");
  const phoneCode = text(body.phone_code) || "+91";
  const phone = text(body.phone);

  if (!EMAIL_PATTERN.test(email)) throw new HttpError("Enter a valid email address.");
  if (!name) throw new HttpError("Name is required.");
  const roleName = await requireRoleExists(admin, roleId);

  // The signup trigger (handle_new_user) creates the public.users row as a
  // CUSTOMER; it is turned into a SUBADMIN right below.
  const { data: created, error: createError } = await admin.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { name, phone_code: phoneCode, phone },
  });
  if (createError || !created.user) {
    const message = createError?.message ?? "Could not create the account.";
    const duplicate = /already|registered|exists/i.test(message);
    throw new HttpError(duplicate ? "An account with this email already exists." : message, duplicate ? 409 : 400);
  }
  const userId = created.user.id;

  const { error: promoteError } = await admin
    .from("users")
    .update({
      role: "SUBADMIN",
      admin_role_id: roleId,
      status: "ACTIVE",
      name,
      phone_code: phoneCode,
      phone_number: phone || null,
    })
    .eq("id", userId);

  if (promoteError) {
    // Roll back. Mark the row as a deleted sub-admin first: that skips the
    // "your account was deleted" email a customer would get, and the lifecycle
    // trigger then removes the login.
    await admin
      .from("users")
      .update({ role: "SUBADMIN", admin_role_id: null, status: "DELETED" })
      .eq("id", userId);
    await admin.auth.admin.deleteUser(userId).catch(() => undefined);
    throw new Error(promoteError.message);
  }

  const emailSent = await sendSubAdminEmail(admin, {
    kind: "created",
    name,
    email,
    password,
    roleName,
  });
  return { user_id: userId, email_sent: emailSent };
}

async function updateSubAdmin(admin: Admin, body: Body) {
  const userId = requireUuid(body.user_id, "user_id");
  const current = await requireSubAdmin(admin, userId);

  const changes: Record<string, unknown> = {};
  if (body.name !== undefined) {
    const name = text(body.name);
    if (!name) throw new HttpError("Name is required.");
    changes.name = name;
  }
  if (body.phone_code !== undefined) changes.phone_code = text(body.phone_code) || "+91";
  if (body.phone !== undefined) changes.phone_number = text(body.phone) || null;
  let newRoleName: string | undefined;
  if (body.admin_role_id !== undefined) {
    const roleId = requireUuid(body.admin_role_id, "admin_role_id");
    const roleName = await requireRoleExists(admin, roleId);
    changes.admin_role_id = roleId;
    // Only a real change of role is worth an email.
    if (roleId !== current.admin_role_id) newRoleName = roleName;
  }

  if (Object.keys(changes).length > 0) {
    const { error } = await admin.from("users").update(changes).eq("id", userId);
    if (error) throw new Error(error.message);
  }

  // The login email: Supabase Auth first (no confirmation needed, the super
  // admin vouches for it); the sync trigger then updates public.users.email.
  let newEmail: string | undefined;
  if (body.email !== undefined) {
    const email = text(body.email).toLowerCase();
    if (!EMAIL_PATTERN.test(email)) throw new HttpError("Enter a valid email address.");
    if (email !== (current.email ?? "").toLowerCase()) {
      const { error } = await admin.auth.admin.updateUserById(userId, { email, email_confirm: true });
      if (error) {
        const duplicate = /already|registered|exists|duplicate/i.test(error.message);
        throw new HttpError(duplicate ? "An account with this email already exists." : error.message, duplicate ? 409 : 400);
      }
      newEmail = email;
    }
  }

  let newPassword: string | undefined;
  if (body.password !== undefined && body.password !== "") {
    newPassword = requirePassword(body.password);
    const { error } = await admin.auth.admin.updateUserById(userId, { password: newPassword });
    if (error) throw new HttpError(error.message);
  }

  let emailSent: boolean | undefined;
  const signInEmail = newEmail ?? current.email;
  if ((newRoleName || newPassword || newEmail) && signInEmail) {
    emailSent = await sendSubAdminEmail(admin, {
      kind: "updated",
      name: (changes.name as string | undefined) ?? current.name ?? "",
      email: signInEmail,
      emailChanged: newEmail !== undefined,
      roleName: newRoleName,
      password: newPassword,
    });
  }

  return { user_id: userId, ...(emailSent === undefined ? {} : { email_sent: emailSent }) };
}

async function setActive(admin: Admin, body: Body, active: boolean) {
  const userId = requireUuid(body.user_id, "user_id");
  const user = await requireSubAdmin(admin, userId);

  const target = active ? "ACTIVE" : "BLOCKED";
  if (user.status !== target) {
    const { error } = await admin.from("users").update({ status: target }).eq("id", userId);
    if (error) throw new Error(error.message);
  }

  const { error: banError } = await admin.auth.admin.updateUserById(userId, {
    ban_duration: active ? "none" : BAN_FOREVER,
  });
  if (banError) throw new Error(banError.message);

  return { user_id: userId, status: target };
}

async function deleteSubAdmin(admin: Admin, body: Body) {
  const userId = requireUuid(body.user_id, "user_id");
  const current = await requireSubAdmin(admin, userId);

  // The lifecycle trigger (handle_user_lifecycle_events) removes the login and,
  // because the account was live, keeps the row as DELETED. The role is cleared
  // so it no longer blocks deleting that admin role.
  const { error } = await admin
    .from("users")
    .update({ status: "DELETED", admin_role_id: null })
    .eq("id", userId);
  if (error) throw new Error(error.message);

  const emailSent = current.email
    ? await sendSubAdminEmail(admin, {
        kind: "removed",
        name: current.name ?? "",
        email: current.email,
      })
    : false;
  return { user_id: userId, email_sent: emailSent };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json({ success: false, error: "Method not allowed" }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
    if (!supabaseUrl || !serviceKey) {
      return json({ success: false, error: "Missing Supabase server credentials" }, 500);
    }

    const auth = await authorizeSuperAdmin(req, supabaseUrl, serviceKey);
    if (!auth.authorized) {
      return json({ success: false, error: auth.error }, auth.status || 401);
    }

    const body: Body = await req.json().catch(() => ({}));
    const admin = createClient(supabaseUrl, serviceKey);

    let result: Record<string, unknown>;
    switch (body.action) {
      case "create":
        result = await createSubAdmin(admin, body);
        break;
      case "update":
        result = await updateSubAdmin(admin, body);
        break;
      case "deactivate":
        result = await setActive(admin, body, false);
        break;
      case "reactivate":
        result = await setActive(admin, body, true);
        break;
      case "delete":
        result = await deleteSubAdmin(admin, body);
        break;
      default:
        throw new HttpError("Unknown action.");
    }

    return json({ success: true, ...result });
  } catch (error) {
    if (error instanceof HttpError) {
      return json({ success: false, error: error.message }, error.status);
    }
    console.error("manage-subadmin error:", error);
    return json(
      { success: false, error: error instanceof Error ? error.message : "Internal Server Error" },
      500,
    );
  }
});
