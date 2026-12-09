
/* =========================================
   SOMA SCHOOLS — TEACHER MANAGEMENT
   Staff records and teaching assignments
   ========================================= */

export const TEACHER_STATUS = {
  ACTIVE: "active",
  INACTIVE: "inactive",
  ON_LEAVE: "on_leave",
  LEFT: "left"
};

function cleanText(value) {
  return typeof value === "string"
    ? value.trim().replace(/\s+/g, " ")
    : "";
}

/**
 * Create a teacher's staff record.
 */
export function createTeacher({
  schoolId,
  staffNumber,
  firstName,
  lastName,
  otherNames = "",
  email = "",
  phone = "",
  employmentDate = null,
  qualifications = [],
  employmentType = "full_time"
}) {
  const first = cleanText(firstName);
  const last = cleanText(lastName);
  const staff = cleanText(staffNumber);

  if (!schoolId) {
    throw new Error("School is required.");
  }

  if (!staff) {
    throw new Error("Staff number is required.");
  }

  if (!first || !last) {
    throw new Error("Teacher's first and last names are required.");
  }

  if (
    email &&
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanText(email))
  ) {
    throw new Error("Enter a valid email address.");
  }

  if (
    !["full_time", "part_time", "contract", "temporary"].includes(
      employmentType
    )
  ) {
    throw new Error("Invalid employment type.");
  }

  return {
    schoolId,
    staffNumber: staff,
    firstName: first,
    lastName: last,
    otherNames: cleanText(otherNames),
    fullName: [
      first,
      cleanText(otherNames),
      last
    ].filter(Boolean).join(" "),
    email: cleanText(email).toLowerCase(),
    phone: cleanText(phone),
    employmentDate,
    qualifications: Array.isArray(qualifications)
      ? [...new Set(qualifications.map(cleanText).filter(Boolean))]
      : [],
    employmentType,
    status: TEACHER_STATUS.ACTIVE,
    createdAt: new Date().toISOString()
  };
}

/**
 * Check for duplicate staff numbers within a school.
 */
export function isStaffNumberTaken(
  staffNumber,
  teachers = [],
  schoolId,
  excludeTeacherId = null
) {
  const target = cleanText(staffNumber).toLowerCase();

  return teachers.some(teacher =>
    teacher.id !== excludeTeacherId &&
    teacher.schoolId === schoolId &&
    teacher.staffNumber?.trim().toLowerCase() === target
  );
}

/**
 * Validate a teacher record.
 */
export function validateTeacher(
  teacher,
  existingTeachers = [],
  excludeTeacherId = null
) {
  const errors = [];

  if (!teacher.schoolId) errors.push("School is required.");
  if (!cleanText(teacher.staffNumber)) errors.push("Staff number is required.");
  if (!cleanText(teacher.firstName)) errors.push("First name is required.");
  if (!cleanText(teacher.lastName)) errors.push("Last name is required.");

  if (
    teacher.email &&
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(teacher.email)
  ) {
    errors.push("Invalid email address.");
  }

  if (
    isStaffNumberTaken(
      teacher.staffNumber,
      existingTeachers,
      teacher.schoolId,
      excludeTeacherId
    )
  ) {
    errors.push("This staff number already exists.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Update a teacher's staff information.
 */
export function updateTeacher(teacher, updates = {}) {
  if (!teacher?.id) {
    throw new Error("A valid teacher record is required.");
  }

  const allowedFields = [
    "staffNumber",
    "firstName",
    "lastName",
    "otherNames",
    "email",
    "phone",
    "employmentDate",
    "qualifications",
    "employmentType"
  ];

  const safeUpdates = {};

  for (const field of allowedFields) {
    if (Object.prototype.hasOwnProperty.call(updates, field)) {
      safeUpdates[field] = updates[field];
    }
  }

  const updated = { ...teacher, ...safeUpdates };

  updated.firstName = cleanText(updated.firstName);
  updated.lastName = cleanText(updated.lastName);
  updated.otherNames = cleanText(updated.otherNames);
  updated.staffNumber = cleanText(updated.staffNumber);
  updated.email = cleanText(updated.email).toLowerCase();
  updated.phone = cleanText(updated.phone);

  if (!updated.firstName || !updated.lastName || !updated.staffNumber) {
    throw new Error("Name and staff number cannot be empty.");
  }

  if (
    updated.email &&
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(updated.email)
  ) {
    throw new Error("Invalid email address.");
  }

  updated.fullName = [
    updated.firstName,
    updated.otherNames,
    updated.lastName
  ].filter(Boolean).join(" ");

  return updated;
}

/**
 * Assign a teacher to a class and subject.
 */
export function createTeachingAssignment({
  schoolId,
  teacherId,
  classId,
  subjectId,
  academicYearId,
  streamId = null
}) {
  if (
    !schoolId ||
    !teacherId ||
    !classId ||
    !subjectId ||
    !academicYearId
  ) {
    throw new Error(
      "School, teacher, class, subject and academic year are required."
    );
  }

  return {
    schoolId,
    teacherId,
    classId,
    streamId,
    subjectId,
    academicYearId,
    status: "active",
    createdAt: new Date().toISOString()
  };
}

/**
 * Check for duplicate teaching assignments.
 */
export function isAssignmentDuplicate(
  assignment,
  assignments = [],
  excludeAssignmentId = null
) {
  return assignments.some(item =>
    item.id !== excludeAssignmentId &&
    item.schoolId === assignment.schoolId &&
    item.teacherId === assignment.teacherId &&
    item.classId === assignment.classId &&
    item.subjectId === assignment.subjectId &&
    item.academicYearId === assignment.academicYearId &&
    item.streamId === assignment.streamId
  );
}

/**
 * Filter teachers.
 */
export function filterTeachers(
  teachers = [],
  {
    schoolId = null,
    status = null,
    employmentType = null
  } = {}
) {
  return teachers.filter(teacher => {
    if (schoolId && teacher.schoolId !== schoolId) return false;
    if (status && teacher.status !== status) return false;
    if (employmentType && teacher.employmentType !== employmentType) return false;
    return true;
  });
}

/**
 * Search teachers.
 */
export function searchTeachers(teachers = [], query = "") {
  const search = cleanText(query).toLowerCase();

  if (!search) return [...teachers];

  return teachers.filter(teacher =>
    [
      teacher.fullName,
      teacher.staffNumber,
      teacher.email,
      teacher.phone
    ]
      .filter(Boolean)
      .join(" ")
      .toLowerCase()
      .includes(search)
  );
}

/**
 * Get assignments belonging to a teacher.
 */
export function getTeacherAssignments(
  assignments = [],
  teacherId,
  academicYearId = null
) {
  return assignments.filter(assignment =>
    assignment.teacherId === teacherId &&
    assignment.status === "active" &&
    (!academicYearId || assignment.academicYearId === academicYearId)
  );
}

/**
 * Change teacher employment status.
 */
export function changeTeacherStatus(teacher, status) {
  if (!teacher?.id) {
    throw new Error("A valid teacher record is required.");
  }

  if (!Object.values(TEACHER_STATUS).includes(status)) {
    throw new Error("Invalid teacher status.");
  }

  return {
    ...teacher,
    status,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Generate teacher statistics.
 */
export function getTeacherStatistics(teachers = []) {
  return {
    total: teachers.length,
    active: teachers.filter(t => t.status === "active").length,
    inactive: teachers.filter(t => t.status === "inactive").length,
    onLeave: teachers.filter(t => t.status === "on_leave").length,
    left: teachers.filter(t => t.status === "left").length
  };
}

/**
 * Sort teachers alphabetically.
 */
export function sortTeachers(teachers = []) {
  return [...teachers].sort((a, b) =>
    (a.fullName || "").localeCompare(b.fullName || "")
  );
    }
