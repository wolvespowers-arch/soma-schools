
import { supabase, isSupabaseReady } from "./supabase.js";

function checkSupabase() {
  if (!isSupabaseReady || !supabase) {
    throw new Error("Supabase is not configured.");
  }
}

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

  if (error) throw error;

  return data || [];
}

export async function getSchoolWorkspace(schoolId) {
  checkSupabase();

  if (!schoolId) {
    throw new Error("School ID is required.");
  }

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

  if (error) throw error;

  return data;
}

export async function updateSchoolWorkspace(schoolId, updates) {
  checkSupabase();

  if (!schoolId) {
    throw new Error("School ID is required.");
  }

  const name = String(updates?.name || "").trim();

  if (!name) {
    throw new Error("School name cannot be empty.");
  }

  const { data, error } = await supabase
    .from("schools")
    .update({ name })
    .eq("id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return data;
}

export async function getSchoolSettings(schoolId) {
  checkSupabase();

  if (!schoolId) {
    throw new Error("School ID is required.");
  }

  const { data, error } = await supabase
    .from("school_settings")
    .select("*")
    .eq("school_id", schoolId)
    .single();

  if (error) throw error;

  return data;
}
