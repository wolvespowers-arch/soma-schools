
import { supabase, isSupabaseReady } from "./supabase.js";

/* ==========================================
   SOMA SCHOOLS
   SCHOOL WORKSPACE MANAGEMENT
   ========================================== */

function checkSupabase() {
  if (!isSupabaseReady || !supabase) {
    throw new Error(
      "Soma Schools is not connected to Supabase. Check your configuration."
    );
  }
}

function validateSchoolId(schoolId) {
  if (!schoolId) {
    throw new Error("School ID is required.");
  }
}

/* ==========================================
   1. GET MY SCHOOL WORKSPACES
   ========================================== */

export async function getSchoolWorkspaces() {
  checkSupabase();

  const { data, error } = await supabase
    .from("school_memberships")
    .select(`
      id,
      school_id,
      role,
      status,
      joined_at,
      schools (
        id,
        name,
        country,
        created_at,
        updated_at
      )
    `)
    .eq("status", "active")
    .order("joined_at", { ascending: false });

  if (error) {
    console.error("Loading school workspaces failed:", error);
    throw error;
  }

  return data || [];
}

/* ==========================================
   2. GET ONE SCHOOL WORKSPACE
   ========================================== */

export async function getSchoolWorkspace(schoolId) {
  checkSupabase();
  validateSchoolId(schoolId);

  const { data, error } = await supabase
    .from("schools")
    .select(`
      id,
      name,
      country,
      created_by,
      created_at,
      updated_at
    `)
    .eq("id", schoolId)
    .single();

  if (error) {
    console.error("Loading school workspace failed:", error);
    throw error;
  }

  return data;
}

/* ==========================================
   3. UPDATE SCHOOL WORKSPACE
   ========================================== */

export async function updateSchoolWorkspace(
  schoolId,
  updates
) {
  checkSupabase();
  validateSchoolId(schoolId);

  if (!updates || typeof updates !== "object") {
    throw new Error("Please provide valid school information.");
  }

  const name = String(updates.name || "").trim();

  if (!name) {
    throw new Error("School name cannot be empty.");
  }

  if (name.length > 150) {
    throw new Error("School name cannot exceed 150 characters.");
  }

  const { data, error } = await supabase
    .from("schools")
    .update({ name })
    .eq("id", schoolId)
    .select(`
      id,
      name,
      country,
      created_by,
      created_at,
      updated_at
    `)
    .single();

  if (error) {
    console.error("Updating school workspace failed:", error);
    throw error;
  }

  return data;
}

/* ==========================================
   4. GET SCHOOL SETTINGS
   ========================================== */

export async function getSchoolSettings(schoolId) {
  checkSupabase();
  validateSchoolId(schoolId);

  const { data, error } = await supabase
    .from("school_settings")
    .select("*")
    .eq("school_id", schoolId)
    .single();

  if (error) {
    console.error("Loading school settings failed:", error);
    throw error;
  }

  return data;
}

/* ==========================================
   5. CHECK WORKSPACE ACCESS
   ========================================== */

export async function hasSchoolWorkspaceAccess(schoolId) {
  checkSupabase();
  validateSchoolId(schoolId);

  const { data, error } = await supabase
    .from("school_memberships")
    .select("id")
    .eq("school_id", schoolId)
    .eq("status", "active")
    .maybeSingle();

  if (error) {
    console.error("Checking workspace access failed:", error);
    throw error;
  }

  return Boolean(data);
    }
