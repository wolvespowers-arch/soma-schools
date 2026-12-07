
import { supabase, isSupabaseReady } from "./supabase.js";

export async function createSchool(schoolName) {
  if (!isSupabaseReady()) {
    throw new Error("Soma Schools is not connected to Supabase.");
  }

  const name = schoolName?.trim();

  if (!name) {
    throw new Error("Please enter your school name.");
  }

  if (name.length < 3) {
    throw new Error("School name must contain at least 3 characters.");
  }

  if (name.length > 150) {
    throw new Error("School name is too long.");
  }

  const { data, error } = await supabase.rpc("create_school", {
    p_school_name: name
  });

  if (error) {
    throw new Error(
      error.message || "Could not create your school workspace."
    );
  }

  return data;
}

export async function getMySchoolMemberships() {
  if (!isSupabaseReady()) {
    throw new Error("Soma Schools is not connected to Supabase.");
  }

  const { data, error } = await supabase
    .from("school_memberships")
    .select("*");

  if (error) {
    throw new Error("Could not load school memberships.");
  }

  return data;
}
