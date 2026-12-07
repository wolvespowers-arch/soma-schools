
/* =========================================
   SOMA SCHOOLS — STUDENT MANAGEMENT
   Learner records, validation and searching
   ========================================= */

export const STUDENT_STATUS = {
  ACTIVE: "active",
  INACTIVE: "inactive",
  TRANSFERRED: "transferred",
  GRADUATED: "graduated"
};

/**
 * Clean and standardise text input.
 */
function cleanText(value) {
  return typeof value === "string"
    ? value.trim().replace(/\s+/g, " ")
    : "";
}

/**
 * Create a new student record.
 */
export function createStudent({
  schoolId,
  admissionNumber,
  firstName,
  lastName,
  otherNames = "",
  classId,
  streamId = null,
  dateOfAdmission = null
}) {
  const admission = cleanText(admissionNumber);
  const first = cleanText(firstName);
  const last = cleanText(lastName);
  const other = cleanText(otherNames);

  if (!schoolId) {
    throw new Error("A school must be selected.");
  }

  if (!admission) {
    throw new Error("Admission number is required.");
  }

  if (!first || !last) {
    throw new Error("First name and last name are required.");
  }

  if (!classId) {
    throw new Error("A class must be selected.");
  }

  return {
    schoolId,
    admissionNumber: admission,
    firstName: first,
    lastName: last,
    otherNames: other,
    fullName: [first, other, last]
      .filter(Boolean)
      .join(" "),
    classId,
    streamId,
    dateOfAdmission,
    status: STUDENT_STATUS.ACTIVE,
    createdAt: new Date().toISOString()
  };
}

/**
 * Check whether an admission number already exists.
 * Comparison ignores letter case and surrounding spaces.
 */
export function isAdmissionNumberTaken(
  admissionNumber,
  students = [],
  excludeStudentId = null
) {
  const target = cleanText(admissionNumber).toLowerCase();

  if (!target) return false;

  return students.some(student =>
    student.id !== excludeStudentId &&
    student.admissionNumber?.trim().toLowerCase() === target
  );
}

/**
 * Validate a student before saving.
 */
export function validateStudent(
  student,
  existingStudents = [],
  excludeStudentId = null
) {
  const errors = [];

  if (!student.schoolId) {
    errors.push("School is required.");
  }

  if (!cleanText(student.admissionNumber)) {
    errors.push("Admission number is required.");
  }

  if (!cleanText(student.firstName)) {
    errors.push("First name is required.");
  }

  if (!cleanText(student.lastName)) {
    errors.push("Last name is required.");
  }

  if (!student.classId) {
    errors.push("Class is required.");
  }

  if (
    isAdmissionNumberTaken(
      student.admissionNumber,
      existingStudents,
      excludeStudentId
    )
  ) {
    errors.push("This admission number already exists.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Update an existing student record.
 */
export function updateStudent(student, updates = {}) {
  if (!student?.id) {
    throw new Error("A valid student record is required.");
  }

  const allowedFields = [
    "admissionNumber",
    "firstName",
    "lastName",
    "otherNames",
    "classId",
    "streamId",
    "dateOfAdmission"
  ];

  const safeUpdates = {};

  for (const field of allowedFields) {
    if (Object.prototype.hasOwnProperty.call(updates, field)) {
      safeUpdates[field] = updates[field];
    }
  }

  const updated = {
    ...student,
    ...safeUpdates
  };

  updated.admissionNumber =
    cleanText(updated.admissionNumber);

  updated.firstName = cleanText(updated.firstName);
  updated.lastName = cleanText(updated.lastName);
  updated.otherNames = cleanText(updated.otherNames);

  if (!updated.firstName || !updated.lastName) {
    throw new Error("Student names cannot be empty.");
  }

  updated.fullName = [
    updated.firstName,
    updated.otherNames,
    updated.lastName
  ].filter(Boolean).join(" ");

  return updated;
}

/**
 * Change a student's status.
 */
export function changeStudentStatus(student, status) {
  if (!student?.id) {
    throw new Error("A valid student record is required.");
  }

  if (!Object.values(STUDENT_STATUS).includes(status)) {
    throw new Error("Invalid student status.");
  }

  return {
    ...student,
    status,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Search students by name or admission number.
 */
export function searchStudents(students = [], query = "") {
  const search = cleanText(query).toLowerCase();

  if (!search) return [...students];

  return students.filter(student => {
    const searchable = [
      student.fullName,
      student.firstName,
      student.lastName,
      student.otherNames,
      student.admissionNumber
    ]
      .filter(Boolean)
      .join(" ")
      .toLowerCase();

    return searchable.includes(search);
  });
}

/**
 * Filter students by class, stream or status.
 */
export function filterStudents(
  students = [],
  {
    classId = null,
    streamId = null,
    status = null
  } = {}
) {
  return students.filter(student => {
    if (classId && student.classId !== classId) {
      return false;
    }

    if (streamId && student.streamId !== streamId) {
      return false;
    }

    if (status && student.status !== status) {
      return false;
    }

    return true;
  });
}

/**
 * Move a student to another class or stream.
 */
export function moveStudent(
  student,
  { classId, streamId = null }
) {
  if (!student?.id) {
    throw new Error("A valid student record is required.");
  }

  if (!classId) {
    throw new Error("Destination class is required.");
  }

  return {
    ...student,
    classId,
    streamId,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Generate student statistics.
 */
export function getStudentStatistics(students = []) {
  return {
    total: students.length,

    active: students.filter(
      s => s.status === STUDENT_STATUS.ACTIVE
    ).length,

    inactive: students.filter(
      s => s.status === STUDENT_STATUS.INACTIVE
    ).length,

    transferred: students.filter(
      s => s.status === STUDENT_STATUS.TRANSFERRED
    ).length,

    graduated: students.filter(
      s => s.status === STUDENT_STATUS.GRADUATED
    ).length
  };
}

/**
 * Sort students alphabetically.
 */
export function sortStudents(
  students = [],
  order = "ascending"
) {
  const direction = order === "descending" ? -1 : 1;

  return [...students].sort((a, b) =>
    (a.fullName || "").localeCompare(
      b.fullName || ""
    ) * direction
  );
}
  
