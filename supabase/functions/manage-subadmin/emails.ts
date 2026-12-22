import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { sendEmail } from "../_shared/email.ts";

/**
 * Emails sent to a sub-admin when the super admin creates, changes or removes
 * the account. Sending is best effort: a mail problem never undoes the change
 * (the function reports `email_sent: false` instead).
 */

type Admin = ReturnType<typeof createClient>;

interface Settings {
  supportEmail: string;
  panelUrl: string;
}

export type SubAdminEmail =
  | { kind: "created"; name: string; email: string; password: string; roleName: string }
  | { kind: "updated"; name: string; email: string; emailChanged?: boolean; roleName?: string; password?: string }
  | { kind: "removed"; name: string; email: string };

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

/** Support address and the admin panel link (ADMIN_PANEL_URL, else the deployed web host). */
async function loadSettings(admin: Admin): Promise<Settings> {
  const settings: Settings = {
    supportEmail: "support@guardup.com",
    panelUrl: (Deno.env.get("ADMIN_PANEL_URL") ?? "").trim().replace(/\/+$/, ""),
  };

  const { data } = await admin
    .from("admin_settings")
    .select("support_email, deeplink_base_url")
    .limit(1)
    .maybeSingle();

  if (data?.support_email) settings.supportEmail = data.support_email;
  if (!settings.panelUrl && data?.deeplink_base_url) {
    settings.panelUrl = String(data.deeplink_base_url).trim().replace(/\/+$/, "");
  }
  return settings;
}

function layout(title: string, body: string, settings: Settings): string {
  return `<!DOCTYPE html>
<html><body style="margin:0;padding:24px;background:#f4f5f7;font-family:Arial,Helvetica,sans-serif;color:#1f2933;">
  <div style="max-width:560px;margin:0 auto;background:#ffffff;border-radius:12px;padding:32px;">
    <h2 style="margin:0 0 16px;font-size:20px;">${escapeHtml(title)}</h2>
    ${body}
    <p style="margin:24px 0 0;font-size:13px;color:#6b7280;">
      Questions? Contact <a href="mailto:${escapeHtml(settings.supportEmail)}">${escapeHtml(settings.supportEmail)}</a>.
    </p>
  </div>
</body></html>`;
}

function credentialsBox(rows: Array<[string, string]>): string {
  const lines = rows
    .map(
      ([label, value]) =>
        `<tr><td style="padding:6px 12px 6px 0;color:#6b7280;">${escapeHtml(label)}</td>` +
        `<td style="padding:6px 0;"><strong style="font-family:monospace;font-size:15px;">${escapeHtml(value)}</strong></td></tr>`,
    )
    .join("");
  return `<table style="margin:16px 0;padding:12px 16px;background:#f4f5f7;border-radius:8px;">${lines}</table>`;
}

function loginButton(settings: Settings): string {
  if (!settings.panelUrl) return "";
  const url = escapeHtml(settings.panelUrl);
  return `<p style="margin:20px 0;"><a href="${url}" style="background:#111827;color:#ffffff;text-decoration:none;padding:12px 20px;border-radius:8px;display:inline-block;">Sign in to the admin panel</a></p>`;
}

function build(mail: SubAdminEmail, settings: Settings): { subject: string; html: string } {
  const greeting = `<p>Hi ${escapeHtml(mail.name || "there")},</p>`;

  switch (mail.kind) {
    case "created":
      return {
        subject: "Your GuardUp admin account",
        html: layout(
          "Welcome to the GuardUp admin panel",
          `${greeting}
           <p>An administrator created a sub-admin account for you with the role <strong>${escapeHtml(mail.roleName)}</strong>.
           Use these details to sign in:</p>
           ${credentialsBox([["Email", mail.email], ["Password", mail.password]])}
           ${loginButton(settings)}
           <p style="color:#b45309;">For your security, change your password after your first sign-in.</p>`,
          settings,
        ),
      };
    case "updated": {
      const changes: string[] = [];
      if (mail.roleName) {
        changes.push(`<p>Your role is now <strong>${escapeHtml(mail.roleName)}</strong>. What you can see and do in the admin panel has changed with it.</p>`);
      }
      if (mail.emailChanged) {
        changes.push(`<p>Your sign-in email is now <strong>${escapeHtml(mail.email)}</strong>.</p>`);
      }
      if (mail.password) {
        changes.push(`<p>Your password was changed. Sign in with:</p>${credentialsBox([["Email", mail.email], ["Password", mail.password]])}`);
      }
      return {
        subject: mail.roleName ? "Your GuardUp admin role changed" : "Your GuardUp admin account was updated",
        html: layout(
          "Your admin account was updated",
          `${greeting}${changes.join("")}${loginButton(settings)}`,
          settings,
        ),
      };
    }
    case "removed":
      return {
        subject: "Your GuardUp admin access was removed",
        html: layout(
          "Your admin access was removed",
          `${greeting}
           <p>Your sub-admin account for the GuardUp admin panel was removed. You can no longer sign in.</p>`,
          settings,
        ),
      };
  }
}

/** Sends [mail]; returns whether it went out. Never throws. */
export async function sendSubAdminEmail(admin: Admin, mail: SubAdminEmail): Promise<boolean> {
  try {
    const settings = await loadSettings(admin);
    const { subject, html } = build(mail, settings);
    await sendEmail({ to: mail.email, subject, html, replyTo: settings.supportEmail });
    return true;
  } catch (error) {
    console.error(`manage-subadmin: ${mail.kind} email failed:`, error);
    return false;
  }
}
