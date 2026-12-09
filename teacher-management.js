
import { supabase, isSupabaseReady } from "./supabase.js";

function checkConnection() {
  if (!(typeof isSupabaseReady === "function" ? isSupabaseReady() : isSupabaseReady) || !supabase) {
    throw new Error("Supabase is not configured.");
  }
}

function clean(value) {
  return typeof value === "string" ? value.trim() : "";
}

// Convert database records into frontend teacher objects.
function mapTeacher(row) {
  return {
    id: row.id,
    schoolId: row.school_id,
    userId: row.user_id,
    staffNumber: row.staff_number,
    firstName: row.first_name,
    lastName: row.last_name,
    otherNames: row.other_names || "",
    email: row.email || "",
    phone: row.phone || "",
    employmentDate: row.employment_date,
    employmentType: row.employment_type,
    status: row.status,
    fullName: [
      row.first_name,
      row.other_names,
      row.last_name
    ].filter(Boolean).join(" "),
    createdAt: row.created_at
  };
}

// Load all teachers belonging to a school.
export async function getSchoolTeachers(schoolId) {
  checkConnection();

  if (!schoolId) {
    throw new Error("School is required.");
  }

  const { data, error } = await supabase
    .from("teachers")
    .select("*")
    .eq("school_id", schoolId)
    .order("first_name");

  if (error) throw error;

  return (data || []).map(mapTeacher);
}

// Find a teacher by ID.
export async function getTeacher(teacherId, schoolId) {
  checkConnection();

  const { data, error } = await supabase
    .from("teachers")
    .select("*")
    .eq("id", teacherId)
    .eq("school_id", schoolId)
    .maybeSingle();

  if (error) throw error;

  return data ? mapTeacher(data) : null;
}

// Create a teacher staff record.
export async function addTeacher({
  schoolId,
  staffNumber,
  firstName,
  lastName,
  otherNames = "",
  email = "",
  phone = "",
  employmentDate = null,
  employmentType = "full_time",
  userId = null
}) {
  checkConnection();

  const staff = clean(staffNumber);
  const first = clean(firstName);
  const last = clean(lastName);

  if (!schoolId || !staff || !first || !last) {
    throw new Error(
      "School, staff number, first name and last name are required."
    );
  }

  if (
    email &&
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(clean(email))
  ) {
    throw new Error("Enter a valid email address.");
  }

  const allowedTypes = [
    "full_time",
    "part_time",
    "contract",
    "temporary"
  ];

  if (!allowedTypes.includes(employmentType)) {
    throw new Error("Invalid employment type.");
  }

  const { data, error } = await supabase
    .from("teachers")
    .insert({
      school_id: schoolId,
      user_id: userId || null,
      staff_number: staff,
      first_name: first,
      last_name: last,
      other_names: clean(otherNames) || null,
      email: clean(email).toLowerCase() || null,
      phone: clean(phone) || null,
      employment_date: employmentDate || null,
      employment_type: employmentType,
      status: "active"
    })
    .select()
    .single();

  if (error) throw error;

  return mapTeacher(data);
}

// Update teacher information.
export async function updateTeacherRecord(
  teacherId,
  schoolId,
  updates = {}
) {
  checkConnection();

  const allowedFields = {
    staffNumber: "staff_number",
    firstName: "first_name",
    lastName: "last_name",
    otherNames: "other_names",
    email: "email",
    phone: "phone",
    employmentDate: "employment_date",
    employmentType: "employment_type",
    status: "status"
  };

  const payload = {};

  for (const [key, column] of Object.entries(allowedFields)) {
    if (Object.prototype.hasOwnProperty.call(updates, key)) {
      payload[column] = updates[key];
    }
  }

  if (payload.staff_number !== undefined) {
    payload.staff_number = clean(payload.staff_number);
  }

  if (payload.first_name !== undefined) {
    payload.first_name = clean(payload.first_name);
  }

  if (payload.last_name !== undefined) {
    payload.last_name = clean(payload.last_name);
  }

  if (payload.email !== undefined) {
    payload.email = clean(payload.email).toLowerCase() || null;
  }

  if (payload.employment_type &&
      !["full_time", "part_time", "contract", "temporary"]
        .includes(payload.employment_type)) {
    throw new Error("Invalid employment type.");
  }

  if (payload.status &&
      !["active", "inactive", "on_leave", "left"]
        .includes(payload.status)) {
    throw new Error("Invalid teacher status.");
  }

  if (!Object.keys(payload).length) {
    throw new Error("No valid changes provided.");
  }

  const { data, error } = await supabase
    .from("teachers")
    .update(payload)
    .eq("id", teacherId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return mapTeacher(data);
}

// Link an existing login account to a teacher record.
export async function linkTeacherAccount(
  teacherId,
  schoolId,
  userId
) {
  checkConnection();

  if (!teacherId || !schoolId || !userId) {
    throw new Error("Teacher, school and user account are required.");
  }

  const { data, error } = await supabase
    .from("teachers")
    .update({ user_id: userId })
    .eq("id", teacherId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return mapTeacher(data);
}

// Create a teaching assignment.
export async function addTeachingAssignment({
  schoolId,
  teacherId,
  classId,
  subjectId,
  academicYearId,
  streamId = null
}) {
  checkConnection();

  if (
    !schoolId ||
    !teacherId ||
    !classId ||
    !subjectId ||
    !academicYearId
  ) {
    throw new Error("All required assignment details must be provided.");
  }

  // Find the class-subject relationship.
  const { data: classSubject, error: subjectError } = await supabase
    .from("class_subjects")
    .select("id")
    .eq("school_id", schoolId)
    .eq("class_id", classId)
    .eq("subject_id", subjectId)
    .maybeSingle();

  if (subjectError) throw subjectError;

  if (!classSubject) {
    throw new Error("This subject is not assigned to the selected class.");
  }

  const { data, error } = await supabase
    .from("teaching_assignments")
    .insert({
      school_id: schoolId,
      teacher_id: teacherId,
      class_subject_id: classSubject.id,
      academic_year_id: academicYearId,
      stream_id: streamId || null,
      status: "active"
    })
    .select()
    .single();

  if (error) throw error;

  return data;
}

// Load assignments for a teacher.
export async function getTeacherAssignmentsFromDB(
  teacherId,
  schoolId,
  academicYearId = null
) {
  checkConnection();

  let query = supabase
    .from("teaching_assignments")
    .select(`
      id,
      school_id,
      teacher_id,
      academic_year_id,
      stream_id,
      status,
      class_subjects (
        class_id,
        subject_id,
        classes (id, name),
        subjects (id, name, code)
      )
    `)
    .eq("school_id", schoolId)
    .eq("teacher_id", teacherId)
    .eq("status", "active");

  if (academicYearId) {
    query = query.eq("academic_year_id", academicYearId);
  }

  const { data, error } = await query;

  if (error) throw error;

  return data || [];
}

// Change an assignment's status.
export async function updateTeachingAssignmentStatus(
  assignmentId,
  schoolId,
  status
) {
  checkConnection();

  if (!["active", "inactive"].includes(status)) {
    throw new Error("Invalid assignment status.");
  }

  const { data, error } = await supabase
    .from("teaching_assignments")
    .update({ status })
    .eq("id", assignmentId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return data;
  }

export async function addTeacherMembership(schoolId, userId) {
  checkConnection();

  if (!schoolId || !userId) {
    throw new Error("School ID and user ID are required.");
  }

  const { data, error } = await supabase.rpc(
    "add_teacher_membership",
    {
      p_school_id: schoolId,
      p_user_id: userId
    }
  );

  if (error) throw error;

  return data;
    }

