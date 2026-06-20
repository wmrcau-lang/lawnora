// =============================================================
//  LAWNORA — Shared Supabase module
//  Drop-in replacement for the old lawnora-firebase.js:
//  same exported function names, so all portals work unchanged.
//  SDK: supabase-js v2 (loaded from CDN below)
// =============================================================
//
//  SETUP
//  1. Paste YOUR project URL + anon key below (Supabase dashboard
//     → Project Settings → API). The anon key is SAFE to ship in
//     front-end code: Row Level Security protects the data.
//     (With a build tool you'd use env vars — see the guide.)
//  2. Run supabase-schema.sql in the SQL editor (creates tables,
//     RLS policies, and the signup trigger).
//  3. Serve pages over http (npx serve / Netlify) — not file://
// =============================================================

import { createClient } from "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm";

// ---- 1. YOUR KEYS (replace both values) ---------------------
const SUPABASE_URL      = "PASTE_SUPABASE_URL";        // e.g. https://abcd1234.supabase.co
const SUPABASE_ANON_KEY = "PASTE_SUPABASE_ANON_KEY";   // the long "anon public" key

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY);

// =============================================================
//  INTERNAL HELPERS
// =============================================================

// Normalise Supabase errors to the codes the portals already understand.
function norm(error) {
  const e = new Error(error?.message || "Request failed");
  const m = (error?.message || "").toLowerCase();
  if (SUPABASE_URL.includes("PASTE_")) { e.message = "PASTE_ your Supabase URL and anon key into lawnora-supabase.js"; e.code = "configuration-not-found"; return e; }
  if (m.includes("invalid login credentials")) e.code = "invalid-credential";
  else if (m.includes("already registered") || m.includes("already been registered") || m.includes("already exists")) e.code = "email-already-in-use";
  else if (m.includes("password should") || m.includes("at least 6")) e.code = "weak-password";
  else if (m.includes("valid email") || m.includes("invalid email") || m.includes("invalid format")) e.code = "invalid-email";
  else if (m.includes("row-level security") || m.includes("policy") || m.includes("permission") || m.includes("not allowed")) e.code = "permission-denied";
  else if (m.includes("provider is not enabled") || (m.includes("unsupported provider"))) e.code = "provider-disabled";
  else if (m.includes("failed to fetch") || m.includes("network")) e.code = "unavailable";
  else e.code = error?.code || "";
  return e;
}
function check({ data, error }) { if (error) throw norm(error); return data; }

// Add a Firestore-style createdAt {seconds} shim so existing portal code
// (e.g. createdAt?.seconds) keeps working with Postgres created_at.
const shim = (r) => r && ({
  ...r,
  createdAt: r.createdAt ?? (r.created_at ? { seconds: Date.parse(r.created_at) / 1000 } : undefined),
});
const rows = (d) => (d || []).map(shim);

// =============================================================
//  AUTH
// =============================================================

// Register a CUSTOMER. A database trigger creates the profile row
// automatically with role 'customer' (see supabase-schema.sql).
export async function registerCustomer({ name, email, password, phone = "", address = "" }) {
  const { data, error } = await supabase.auth.signUp({
    email, password,
    options: { data: { name, phone, address } },
  });
  if (error) throw norm(error);
  if (data.user && !data.session) {
    const e = new Error("Account created — check your email and click the confirmation link, then sign in. (Or disable 'Confirm email' in Supabase Auth settings for instant sign-in.)");
    e.code = "confirm-email"; throw e;
  }
  return data.user;
}

export async function login(email, password) {
  const { data, error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) throw norm(error);
  return { user: withUid(data.user), role: await getRole(data.user.id) };
}

export async function logout() {
  try { await supabase.auth.signOut(); } catch {}
  // Clear Supabase tokens + session storage so the next portal starts clean
  // (keeps non-auth prefs like the dark-mode setting).
  try {
    Object.keys(localStorage).forEach((k) => { if (k.startsWith("sb-")) localStorage.removeItem(k); });
    sessionStorage.clear();
  } catch {}
}

// Google sign-in. Works once Google is enabled in
// Supabase -> Authentication -> Providers (needs a Google OAuth client).
export async function loginWithGoogle() {
  const clean = location.origin + location.pathname; // strip ?query/#hash so the OAuth callback returns cleanly
  const { error } = await supabase.auth.signInWithOAuth({
    provider: "google",
    options: { redirectTo: clean, queryParams: { access_type: "offline", prompt: "consent" } },
  });
  if (error) throw norm(error);
}

export async function resetPassword(email) {
  const { error } = await supabase.auth.resetPasswordForEmail(email, {
    redirectTo: location.origin + location.pathname,
  });
  if (error) throw norm(error);
}

// Complete the reset flow: called on the reset page after the user
// arrives via the email link (Supabase signs them in with a recovery session).
export async function updatePassword(newPassword) {
  const { error } = await supabase.auth.updateUser({ password: newPassword });
  if (error) throw norm(error);
}
// Change the signed-in user's email (Supabase sends confirmation links).
export async function updateEmail(newEmail) {
  const { error } = await supabase.auth.updateUser({ email: newEmail });
  if (error) throw norm(error);
}
// Fires when the user lands from a password-recovery email link.
export function onRecovery(cb) {
  supabase.auth.onAuthStateChange((event) => { if (event === "PASSWORD_RECOVERY") cb(); });
}

export async function getRole(uid) {
  const { data } = await supabase.from("profiles").select("role").eq("id", uid).maybeSingle();
  return data?.role ?? null;
}

// Firebase used user.uid; Supabase uses user.id — alias it.
const withUid = (u) => u && ({ ...u, uid: u.id });

// Watch auth state; callback gets { user, role, profile } or null.
export function watchAuth(callback) {
  let lastUid; // avoid duplicate fires on token refresh / tab focus
  const handle = async (session) => {
    if (!session?.user) return callback(null);
    const { data: profile } = await supabase.from("profiles").select("*").eq("id", session.user.id).maybeSingle();
    callback({ user: withUid(session.user), role: profile?.role ?? null, profile: shim(profile) });
  };
  const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, session) => {
    const uid = session?.user?.id || null;
    if (uid === lastUid) return;
    lastUid = uid;
    handle(session);
  });
  return () => subscription.unsubscribe();
}

export function requireRole(role, loginUrl) {
  return new Promise((resolve) => {
    watchAuth((session) => {
      if (!session) { location.href = loginUrl; return; }
      if (role && session.role !== role) {
        alert("This account does not have access to this portal.");
        if (!location.pathname.endsWith(loginUrl)) location.href = loginUrl; // never redirect to self (no loops)
        return;
      }
      resolve(session);
    });
  });
}

// =============================================================
//  BOOKINGS
// =============================================================
export async function createBooking(data) {
  return check(await supabase.from("bookings").insert([{ ...data, status: "pending" }]).select().single());
}
export async function myBookings(uid) {
  return rows(check(await supabase.from("bookings").select("*").eq("customerId", uid).order("date", { ascending: true })));
}
export async function assignedBookings(staffId) {
  return rows(check(await supabase.from("bookings").select("*").eq("assignedStaffId", staffId).order("date", { ascending: true })));
}
export async function allBookings() {
  return rows(check(await supabase.from("bookings").select("*").order("date", { ascending: true })));
}
export async function updateBookingStatus(id, status) { return check(await supabase.from("bookings").update({ status }).eq("id", id)); }
export async function assignBooking(id, staffId)      { return check(await supabase.from("bookings").update({ assignedStaffId: staffId }).eq("id", id)); }
export async function updateBooking(id, data)         { return check(await supabase.from("bookings").update(data).eq("id", id)); }
export async function deleteBooking(id)               { return check(await supabase.from("bookings").delete().eq("id", id)); }

// =============================================================
//  INVOICES
// =============================================================
export async function myInvoices(uid) {
  return rows(check(await supabase.from("invoices").select("*").eq("customerId", uid).order("created_at", { ascending: false })));
}
export async function allInvoices() {
  return rows(check(await supabase.from("invoices").select("*").order("created_at", { ascending: false })));
}
export async function createInvoice(data)      { return check(await supabase.from("invoices").insert([{ status: "sent", ...data }]).select().single()); }
export async function updateInvoice(id, data)  { return check(await supabase.from("invoices").update(data).eq("id", id)); }

// =============================================================
//  USERS (profiles)
// =============================================================
export async function allCustomers() {
  return rows(check(await supabase.from("profiles").select("*").eq("role", "customer").order("created_at", { ascending: false })));
}
export async function allStaff() {
  return rows(check(await supabase.from("profiles").select("*").eq("role", "staff")));
}
export async function addCustomerRecord(data) {
  return check(await supabase.from("profiles").insert([{ role: "customer", noLogin: true, ...data }]).select().single());
}
export async function updateUserDoc(id, data) { return check(await supabase.from("profiles").update(data).eq("id", id)); }
export async function deleteUserDoc(id)       { return check(await supabase.from("profiles").delete().eq("id", id)); }
export async function setUserRole(id, role)   { return check(await supabase.from("profiles").update({ role }).eq("id", id)); }
export async function updateMyProfile(uid, data) { return check(await supabase.from("profiles").update(data).eq("id", uid)); }

// =============================================================
//  EXPENSES (admin)
// =============================================================
export async function logExpense(data) { return check(await supabase.from("expenses").insert([data]).select().single()); }
export async function allExpenses() {
  return rows(check(await supabase.from("expenses").select("*").order("created_at", { ascending: false })));
}

// =============================================================
//  TIMESHEETS (staff)
// =============================================================
export async function startShift(staffId) {
  return check(await supabase.from("timesheets").insert([{
    staffId, clockIn: new Date().toISOString(), date: new Date().toISOString().slice(0, 10),
  }]).select().single());
}
export async function endShift(id, hours) {
  return check(await supabase.from("timesheets").update({ clockOut: new Date().toISOString(), hours }).eq("id", id));
}
export async function myShifts(staffId) {
  return rows(check(await supabase.from("timesheets").select("*").eq("staffId", staffId).order("clockIn", { ascending: false })));
}
export async function allTimesheets() {
  return rows(check(await supabase.from("timesheets").select("*")));
}

// =============================================================
//  LEAVE
// =============================================================
// "from"/"to" are stored as fromDate/toDate in Postgres; map both ways.
export async function requestLeave(data) {
  const { from, to, ...rest } = data;
  return check(await supabase.from("leave").insert([{ ...rest, fromDate: from, toDate: to, status: "pending" }]).select().single());
}
const leaveShim = (r) => ({ ...shim(r), from: r.fromDate, to: r.toDate });
export async function myLeave(staffId) {
  return check(await supabase.from("leave").select("*").eq("staffId", staffId).order("created_at", { ascending: false })).map(leaveShim);
}
export async function allLeave() {
  return check(await supabase.from("leave").select("*").order("created_at", { ascending: false })).map(leaveShim);
}
export async function setLeaveStatus(id, status) { return check(await supabase.from("leave").update({ status }).eq("id", id)); }

// =============================================================
//  QUOTES
// =============================================================
export async function createQuote(data) {
  return check(await supabase.from("quotes").insert([{ status: "draft", ...data }]).select().single());
}
export async function allQuotes() {
  return rows(check(await supabase.from("quotes").select("*").order("created_at", { ascending: false })));
}
export async function myQuotes(uid) {
  return rows(check(await supabase.from("quotes").select("*").eq("customerId", uid).order("created_at", { ascending: false })));
}
export async function updateQuote(id, data) { return check(await supabase.from("quotes").update(data).eq("id", id)); }
export async function deleteQuote(id)       { return check(await supabase.from("quotes").delete().eq("id", id)); }
// Customer accepts/declines via a guarded DB function (cannot alter amounts).
export async function respondQuote(id, response) {
  const { error } = await supabase.rpc("respond_quote", { qid: id, resp: response });
  if (error) throw norm(error);
}

// =============================================================
//  NOTIFICATIONS
// =============================================================
// Fire-and-forget: notification failures must never break the main action.
export async function notify(userId, title, body, type = "info", target = null, refId = null) {
  try { await supabase.from("notifications").insert([{ userId, title, body, type, target, refId }]); } catch {}
}
export async function notifyAdmins(title, body, type = "info", target = null, refId = null) {
  try { await supabase.rpc("notify_admins", { t: title, b: body, ty: type, tg: target, rid: refId }); } catch {}
}
export async function myNotifications(uid) {
  return rows(check(await supabase.from("notifications").select("*")
    .eq("userId", uid).order("created_at", { ascending: false }).limit(25)));
}
export async function markRead(id) {
  try { await supabase.from("notifications").update({ read: true }).eq("id", id); } catch {}
}
export async function markAllRead(uid) {
  try { await supabase.from("notifications").update({ read: true }).eq("userId", uid).eq("read", false); } catch {}
}

// =============================================================
//  PAYROLL
// =============================================================
export async function createPayroll(data) {
  return check(await supabase.from("payrolls").insert([{ status: "pending", ...data }]).select().single());
}
export async function addPayrollItems(items) {
  if (!items || !items.length) return [];
  return check(await supabase.from("payroll_items").insert(items).select());
}
export async function allPayrolls() {
  return rows(check(await supabase.from("payrolls").select("*").order("created_at", { ascending: false })));
}
export async function myPayrolls(staffId) {
  return rows(check(await supabase.from("payrolls").select("*").eq("staffId", staffId).order("created_at", { ascending: false })));
}
export async function payrollItems(payrollId) {
  return rows(check(await supabase.from("payroll_items").select("*").eq("payrollId", payrollId).order("jobDate", { ascending: true })));
}
export async function updatePayroll(id, data) { return check(await supabase.from("payrolls").update(data).eq("id", id)); }
export async function deletePayroll(id) {
  try { await supabase.from("payroll_items").delete().eq("payrollId", id); } catch {}
  return check(await supabase.from("payrolls").delete().eq("id", id));
}

// =============================================================
//  MESSAGES (customer <-> Lawnora team)
// =============================================================
export async function sendMessage(data) {
  return check(await supabase.from("messages").insert([data]).select().single());
}
export async function myMessages(uid) {
  return rows(check(await supabase.from("messages").select("*")
    .or("fromId.eq." + uid + ",toId.eq." + uid)
    .order("created_at", { ascending: true }).limit(200)));
}
export async function allMessages() {
  return rows(check(await supabase.from("messages").select("*")
    .order("created_at", { ascending: false }).limit(200)));
}

// =============================================================
//  SETTINGS (admin switches, e.g. payments visibility)
// =============================================================
export async function getSetting(key, fallback = null) {
  try {
    const { data } = await supabase.from("settings").select("value").eq("key", key).maybeSingle();
    return data ? data.value : fallback;
  } catch { return fallback; }
}
export async function setSetting(key, value) {
  return check(await supabase.from("settings").upsert({ key, value, updated_at: new Date().toISOString() }));
}

// =============================================================
//  BACKUP (admin)
// =============================================================
export async function backupAll() {
  const out = { exportedAt: new Date().toISOString() };
  for (const t of ["profiles", "bookings", "invoices", "expenses", "timesheets", "leave"]) {
    try { out[t] = check(await supabase.from(t).select("*")); }
    catch (e) { out[t] = { error: e.code || String(e) }; }
  }
  return out;
}

// =============================================================
//  STORAGE (job photos — used in the photo-upload phase)
//  Bucket "job-photos" is created by supabase-schema.sql.
// =============================================================
// Shrink a photo in the browser before upload (saves storage + loads fast).
export async function compressImage(file, maxDim = 1280, quality = 0.8) {
  try {
    const bmp = await createImageBitmap(file);
    const scale = Math.min(1, maxDim / Math.max(bmp.width, bmp.height));
    const w = Math.round(bmp.width * scale), h = Math.round(bmp.height * scale);
    const canvas = document.createElement("canvas");
    canvas.width = w; canvas.height = h;
    canvas.getContext("2d").drawImage(bmp, 0, 0, w, h);
    const blob = await new Promise((r) => canvas.toBlob(r, "image/jpeg", quality));
    return blob || file;
  } catch { return file; } // not an image / unsupported — upload as-is
}

export async function uploadJobPhoto(bookingId, file, label = "photo") {
  const path = `${bookingId}/${label}-${Date.now()}.jpg`;
  const { error } = await supabase.storage.from("job-photos").upload(path, file, { upsert: true });
  if (error) throw norm(error);
  return path;
}
export async function jobPhotoUrl(path) {
  const { data, error } = await supabase.storage.from("job-photos").createSignedUrl(path, 3600);
  if (error) throw norm(error);
  return data.signedUrl;
}

// ===================== CAREERS / HRM =====================
export async function createVacancy(data)  { return shim(check(await supabase.from("job_vacancies").insert([{ active: true, ...data }]).select().single())); }
export async function allVacancies()       { return rows(check(await supabase.from("job_vacancies").select("*").order("created_at", { ascending: false }))); }
export async function activeVacancies()    { return rows(check(await supabase.from("job_vacancies").select("*").eq("active", true).order("created_at", { ascending: false }))); }
export async function updateVacancy(id, d) { check(await supabase.from("job_vacancies").update(d).eq("id", id)); }
export async function deleteVacancy(id)    { check(await supabase.from("job_vacancies").delete().eq("id", id)); }

export async function submitApplication(d) { return shim(check(await supabase.from("job_applications").insert([{ status: "New", ...d }]).select().single())); }
export async function allApplications()    { return rows(check(await supabase.from("job_applications").select("*").order("created_at", { ascending: false }))); }
export async function updateApplication(id, d) { check(await supabase.from("job_applications").update(d).eq("id", id)); }
export async function deleteApplication(id)    { check(await supabase.from("job_applications").delete().eq("id", id)); }

export async function scheduleInterview(d) { return shim(check(await supabase.from("interviews").insert([d]).select().single())); }
export async function allInterviews()      { return rows(check(await supabase.from("interviews").select("*").order("created_at", { ascending: false }))); }
export async function updateInterview(id, d) { check(await supabase.from("interviews").update(d).eq("id", id)); }

export async function uploadApplicationFile(appKey, file, label = "resume") {
  const ext = (file.name || "file").split(".").pop();
  const path = `${appKey}/${label}-${Date.now()}.${ext}`;
  check(await supabase.storage.from("applications").upload(path, file, { upsert: true }));
  return path;
}
export async function applicationFileUrl(path) {
  const { data } = check(await supabase.storage.from("applications").createSignedUrl(path, 3600)) || {};
  return data?.signedUrl;
}

// ===================== WEBSITE CMS =====================
// Generic content collections (services, news, pricing, areas, whyUs, projects)
export async function cmsCreate(table, data) { return shim(check(await supabase.from(table).insert([data]).select().single())); }
export async function cmsAll(table)          { return rows(check(await supabase.from(table).select("*").order("created_at", { ascending: false }))); }
export async function cmsActive(table)        { return rows(check(await supabase.from(table).select("*").eq("active", true).order("sort", { ascending: true }))); }
export async function cmsUpdate(table, id, d) { check(await supabase.from(table).update(d).eq("id", id)); }
export async function cmsDelete(table, id)    { check(await supabase.from(table).delete().eq("id", id)); }
// Contact settings — single row keyed 'main'
export async function getContact()      { const d = await supabase.from("contact_settings").select("*").eq("id", "main").maybeSingle(); if (d.error) throw norm(d.error); return d.data; }
export async function saveContact(data) { check(await supabase.from("contact_settings").upsert([{ id: "main", ...data }])); }
// CMS image upload (news images, before/after project photos) to a public bucket
export async function uploadCmsImage(folder, file) {
  const ext = (file.name || "img").split(".").pop();
  const path = `${folder}/${Date.now()}.${ext}`;
  check(await supabase.storage.from("cms").upload(path, file, { upsert: true }));
  const { data } = supabase.storage.from("cms").getPublicUrl(path);
  return data.publicUrl;
}

// ===================== PUBLIC WEBSITE BOOKING REQUESTS =====================
// Anonymous visitors submit a lead; admins review it and convert to a booking.
export async function submitPublicRequest(data) {
  return shim(check(await supabase.from("booking_requests").insert([{ status: "new", source: "website", ...data }]).select().single()));
}
export async function allRequests() {
  return rows(check(await supabase.from("booking_requests").select("*").order("created_at", { ascending: false })));
}
export async function updateRequest(id, data) {
  check(await supabase.from("booking_requests").update(data).eq("id", id));
}
export async function deleteRequest(id) {
  check(await supabase.from("booking_requests").delete().eq("id", id));
}

// ===================== CONTACT FORM MESSAGES (admin inbox) =====================
export async function submitContactMessage(data) {
  return shim(check(await supabase.from("contact_messages").insert([{ status: "new", source: "website", ...data }]).select().single()));
}
export async function allContactMessages() {
  return rows(check(await supabase.from("contact_messages").select("*").order("created_at", { ascending: false })));
}
export async function updateContactMessage(id, data) {
  check(await supabase.from("contact_messages").update(data).eq("id", id));
}
export async function deleteContactMessage(id) {
  check(await supabase.from("contact_messages").delete().eq("id", id));
}
