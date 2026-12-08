
import { supabase, isSupabaseReady } from "./supabase.js";

export async function createSchool(schoolName) {
  if (!isSupabaseReady || !supabase) {
    throw new Error("Supabase is not configured.");
  }

  const name = String(schoolName || "").trim();

  if (!name) {
    throw new Error("Please enter your school's name.");
  }

  const { data, error } = await supabase.rpc("create_school", {
    p_name: name
  });

  if (error) throw error;

  return data;
}

export async function getMySchoolMemberships() {
  if (!isSupabaseReady || !supabase) {
    throw new Error("Supabase is not configured.");
  }

  const { data, error } = await supabase
    .from("school_memberships")
    .select("*");

  if (error) throw error;

  return data || [];
}
