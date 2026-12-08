
import { supabase, isSupabaseReady } from "./supabase.js";

/* ==========================================
   SOMA SCHOOLS
   SCHOOL MANAGEMENT
   ========================================== */

/* Check Supabase configuration */
function checkSupabase() {
  if (!isSupabaseReady || !supabase) {
    throw new Error(
      "Soma Schools is not connected to Supabase. Please check your configuration."
    );
  }
}

/* ==========================================
   CREATE SCHOOL
   ========================================== */

export async function createSchool(schoolName) {
  checkSupabase();

  const name = String(schoolName || "").trim();

  if (!name) {
    throw new Error("Please enter your school's name.");
  }

  if (name.length < 2) {
    throw new Error("School name must contain at least 2 characters.");
  }

  if (name.length > 150) {
    throw new Error("School name is too long. Maximum 150 characters.");
  }

  const { data, error } = await supabase.rpc("create_school", {
    p_name: name
  });

  if (error) {
    console.error("School creation failed:", error);
    throw error;
  }

  if (!data) {
    throw new Error(
      "The school was not created. Please try again."
    );
  }

  return data;
}

/* ==========================================
   GET MY SCHOOL MEMBERSHIPS
   ========================================== */

export async function getMySchoolMemberships() {
  checkSupabase();

  const { data, error } = await supabase
    .from("school_memberships")
    .select("*")
    .order("created_at", { ascending: true });

  if (error) {
    console.error("Could not load school memberships:", error);
    throw error;
  }

  return data || [];
}

/* ==========================================
   GET CURRENT USER'S SCHOOL MEMBERSHIPS
   ========================================== */

export async function getMySchools() {
  return await getMySchoolMemberships();
    }
