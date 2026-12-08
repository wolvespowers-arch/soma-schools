
import { supabase, isSupabaseReady } from "./supabase.js";

const YEAR_STATUSES = [
  "planned",
  "active",
  "completed"
];

const TERM_STATUSES = [
  "upcoming",
  "active",
  "completed"
];

function ensureSupabase() {
  if (!isSupabaseReady || !supabase) {
    throw new Error("Supabase is not configured.");
  }
}

function validateDates(startDate, endDate) {
  if (!startDate || !endDate) {
    throw new Error("Both start and end dates are required.");
  }

  if (new Date(endDate) <= new Date(startDate)) {
    throw new Error("End date must be later than start date.");
  }
}

function validateName(name) {
  if (!name || !name.trim()) {
    throw new Error("A name is required.");
  }

  return name.trim();
}

// ACADEMIC YEARS

export async function getAcademicYears(schoolId) {
  ensureSupabase();

  const { data, error } = await supabase
    .from("academic_years")
    .select("*")
    .eq("school_id", schoolId)
    .order("start_date", { ascending: false });

  if (error) throw error;

  return data || [];
}

export async function createAcademicYear({
  schoolId,
  name,
  startDate,
  endDate
}) {
  ensureSupabase();

  if (!schoolId) {
    throw new Error("A school must be selected.");
  }

  const cleanName = validateName(name);
  validateDates(startDate, endDate);

  const { data, error } = await supabase
    .from("academic_years")
    .insert({
      school_id: schoolId,
      name: cleanName,
      start_date: startDate,
      end_date: endDate,
      status: "planned"
    })
    .select()
    .single();

  if (error) throw error;

  return data;
}

export async function updateAcademicYear(yearId, updates) {
  ensureSupabase();

  if (!yearId) {
    throw new Error("Academic year ID is required.");
  }

  const allowedUpdates = {};

  if (updates.name !== undefined) {
    allowedUpdates.name = validateName(updates.name);
  }

  if (updates.startDate !== undefined) {
    allowedUpdates.start_date = updates.startDate;
  }

  if (updates.endDate !== undefined) {
    allowedUpdates.end_date = updates.endDate;
  }

  if (Object.keys(allowedUpdates).length === 0) {
    throw new Error("No valid changes were provided.");
  }

  const { data: current, error: fetchError } = await supabase
    .from("academic_years")
    .select("start_date, end_date")
    .eq("id", yearId)
    .single();

  if (fetchError) throw fetchError;

  validateDates(
    allowedUpdates.start_date ?? current.start_date,
    allowedUpdates.end_date ?? current.end_date
  );

  const { data, error } = await supabase
    .from("academic_years")
    .update(allowedUpdates)
    .eq("id", yearId)
    .select()
    .single();

  if (error) throw error;

  return data;
}

export async function updateAcademicYearStatus(yearId, status) {
  ensureSupabase();

  if (!YEAR_STATUSES.includes(status)) {
    throw new Error("Invalid academic year status.");
  }

  const { data, error } = await supabase
    .from("academic_years")
    .update({ status })
    .eq("id", yearId)
    .select()
    .single();

  if (error) throw error;

  return data;
}

// ACADEMIC TERMS

export async function getAcademicTerms(academicYearId) {
  ensureSupabase();

  const { data, error } = await supabase
    .from("academic_terms")
    .select("*")
    .eq("academic_year_id", academicYearId)
    .order("term_number", { ascending: true });

  if (error) throw error;

  return data || [];
}

export async function createAcademicTerm({
  schoolId,
  academicYearId,
  name,
  termNumber,
  startDate,
  endDate
}) {
  ensureSupabase();

  if (!schoolId || !academicYearId) {
    throw new Error("School and academic year are required.");
  }

  const cleanName = validateName(name);
  validateDates(startDate, endDate);

  if (!Number.isInteger(Number(termNumber)) || Number(termNumber) < 1) {
    throw new Error("Term number must be a positive whole number.");
  }

  const { data: year, error: yearError } = await supabase
    .from("academic_years")
    .select("id, school_id, start_date, end_date")
    .eq("id", academicYearId)
    .eq("school_id", schoolId)
    .single();

  if (yearError) throw yearError;

  if (
    startDate < year.start_date ||
    endDate > year.end_date
  ) {
    throw new Error(
      "Term dates must fall within the academic year dates."
    );
  }

  const { data, error } = await supabase
    .from("academic_terms")
    .insert({
      school_id: schoolId,
      academic_year_id: academicYearId,
      name: cleanName,
      term_number: Number(termNumber),
      start_date: startDate,
      end_date: endDate,
      status: "upcoming"
    })
    .select()
    .single();

  if (error) throw error;

  return data;
}

export async function updateAcademicTerm(termId, updates) {
  ensureSupabase();

  if (!termId) {
    throw new Error("Academic term ID is required.");
  }

  const allowedUpdates = {};

  if (updates.name !== undefined) {
    allowedUpdates.name = validateName(updates.name);
  }

  if (updates.termNumber !== undefined) {
    const number = Number(updates.termNumber);

    if (!Number.isInteger(number) || number < 1) {
      throw new Error("Term number must be a positive whole number.");
    }

    allowedUpdates.term_number = number;
  }

  if (updates.startDate !== undefined) {
    allowedUpdates.start_date = updates.startDate;
  }

  if (updates.endDate !== undefined) {
    allowedUpdates.end_date = updates.endDate;
  }

  if (Object.keys(allowedUpdates).length === 0) {
    throw new Error("No valid changes were provided.");
  }

  const { data: current, error: fetchError } = await supabase
    .from("academic_terms")
    .select(`
      school_id,
      academic_year_id,
      start_date,
      end_date
    `)
    .eq("id", termId)
    .single();

  if (fetchError) throw fetchError;

  const startDate =
    allowedUpdates.start_date ?? current.start_date;

  const endDate =
    allowedUpdates.end_date ?? current.end_date;

  validateDates(startDate, endDate);

  const { data: year, error: yearError } = await supabase
    .from("academic_years")
    .select("start_date, end_date")
    .eq("id", current.academic_year_id)
    .eq("school_id", current.school_id)
    .single();

  if (yearError) throw yearError;

  if (
    startDate < year.start_date ||
    endDate > year.end_date
  ) {
    throw new Error(
      "Term dates must fall within the academic year dates."
    );
  }

  const { data, error } = await supabase
    .from("academic_terms")
    .update(allowedUpdates)
    .eq("id", termId)
    .select()
    .single();

  if (error) throw error;

  return data;
}

export async function updateAcademicTermStatus(termId, status) {
  ensureSupabase();

  if (!TERM_STATUSES.includes(status)) {
    throw new Error("Invalid academic term status.");
  }

  const { data, error } = await supabase
    .from("academic_terms")
    .update({ status })
    .eq("id", termId)
    .select()
    .single();

  if (error) throw error;

  return data;
}
