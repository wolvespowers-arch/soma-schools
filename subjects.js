
/* =========================================
   SOMA SCHOOLS — SUBJECT MANAGEMENT
   School-specific subject configuration
   ========================================= */

import { CLASS_LEVELS } from "./classes.js";

export const SUBJECT_STATUS = {
  ACTIVE: "active",
  INACTIVE: "inactive"
};

export const SUBJECT_CATEGORIES = {
  CORE: "core",
  ELECTIVE: "elective",
  PRACTICAL: "practical",
  DEVELOPMENTAL: "developmental",
  OTHER: "other"
};

function cleanText(value) {
  return typeof value === "string"
    ? value.trim().replace(/\s+/g, " ")
    : "";
}

/**
 * Create a subject definition.
 */
export function createSubject({
  schoolId,
  name,
  code = "",
  levels = [],
  category = SUBJECT_CATEGORIES.CORE,
  description = ""
}) {
  const subjectName = cleanText(name);
  const subjectCode = cleanText(code);

  if (!schoolId) {
    throw new Error("School is required.");
  }

  if (!subjectName) {
    throw new Error("Subject name is required.");
  }

  if (
    !Array.isArray(levels) ||
    levels.length === 0 ||
    levels.some(level =>
      !Object.values(CLASS_LEVELS).includes(level)
    )
  ) {
    throw new Error("Select at least one valid education level.");
  }

  if (!Object.values(SUBJECT_CATEGORIES).includes(category)) {
    throw new Error("Invalid subject category.");
  }

  return {
    schoolId,
    name: subjectName,
    code: subjectCode || null,
    levels: [...new Set(levels)],
    category,
    description: cleanText(description),
    status: SUBJECT_STATUS.ACTIVE,
    createdAt: new Date().toISOString()
  };
}

/**
 * Check for an existing subject name.
 */
export function isSubjectNameTaken(
  name,
  subjects = [],
  schoolId,
  excludeSubjectId = null
) {
  const target = cleanText(name).toLowerCase();

  return subjects.some(subject =>
    subject.id !== excludeSubjectId &&
    subject.schoolId === schoolId &&
    subject.name?.trim().toLowerCase() === target
  );
}

/**
 * Check whether a subject code already exists.
 */
export function isSubjectCodeTaken(
  code,
  subjects = [],
  schoolId,
  excludeSubjectId = null
) {
  const target = cleanText(code).toLowerCase();

  if (!target) return false;

  return subjects.some(subject =>
    subject.id !== excludeSubjectId &&
    subject.schoolId === schoolId &&
    subject.code?.trim().toLowerCase() === target
  );
}

/**
 * Validate subject details.
 */
export function validateSubject(
  subject,
  existingSubjects = [],
  excludeSubjectId = null
) {
  const errors = [];

  if (!subject.schoolId) {
    errors.push("School is required.");
  }

  if (!cleanText(subject.name)) {
    errors.push("Subject name is required.");
  }

  if (
    !Array.isArray(subject.levels) ||
    subject.levels.length === 0 ||
    subject.levels.some(level =>
      !Object.values(CLASS_LEVELS).includes(level)
    )
  ) {
    errors.push("At least one valid education level is required.");
  }

  if (!Object.values(SUBJECT_CATEGORIES).includes(subject.category)) {
    errors.push("Invalid subject category.");
  }

  if (
    isSubjectNameTaken(
      subject.name,
      existingSubjects,
      subject.schoolId,
      excludeSubjectId
    )
  ) {
    errors.push("This subject name already exists.");
  }

  if (
    isSubjectCodeTaken(
      subject.code,
      existingSubjects,
      subject.schoolId,
      excludeSubjectId
    )
  ) {
    errors.push("This subject code already exists.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Update an existing subject.
 */
export function updateSubject(subject, updates = {}) {
  if (!subject?.id) {
    throw new Error("A valid subject record is required.");
  }

  const allowedFields = [
    "name",
    "code",
    "levels",
    "category",
    "description"
  ];

  const safeUpdates = {};

  for (const field of allowedFields) {
    if (Object.prototype.hasOwnProperty.call(updates, field)) {
      safeUpdates[field] = updates[field];
    }
  }

  const updated = {
    ...subject,
    ...safeUpdates
  };

  updated.name = cleanText(updated.name);
  updated.code = cleanText(updated.code) || null;
  updated.description = cleanText(updated.description);

  if (
    !Array.isArray(updated.levels) ||
    updated.levels.length === 0 ||
    updated.levels.some(level =>
      !Object.values(CLASS_LEVELS).includes(level)
    )
  ) {
    throw new Error("Invalid education levels.");
  }

  if (!Object.values(SUBJECT_CATEGORIES).includes(updated.category)) {
    throw new Error("Invalid subject category.");
  }

  updated.levels = [...new Set(updated.levels)];

  return updated;
}

/**
 * Filter subjects by education level.
 */
export function getSubjectsByLevel(
  subjects = [],
  level,
  includeInactive = false
) {
  return subjects.filter(subject =>
    subject.levels?.includes(level) &&
    (includeInactive || subject.status === SUBJECT_STATUS.ACTIVE)
  );
}

/**
 * Get subjects assigned to a particular class.
 */
export function getSubjectsForClass(
  subjects = [],
  classRecord
) {
  if (!classRecord?.level) return [];

  return getSubjectsByLevel(
    subjects,
    classRecord.level
  );
}

/**
 * Filter subjects by category.
 */
export function getSubjectsByCategory(
  subjects = [],
  category
) {
  return subjects.filter(subject =>
    subject.category === category &&
    subject.status === SUBJECT_STATUS.ACTIVE
  );
}

/**
 * Activate or deactivate a subject.
 */
export function changeSubjectStatus(subject, status) {
  if (!subject?.id) {
    throw new Error("A valid subject record is required.");
  }

  if (!Object.values(SUBJECT_STATUS).includes(status)) {
    throw new Error("Invalid subject status.");
  }

  return {
    ...subject,
    status,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Search subjects by name or code.
 */
export function searchSubjects(subjects = [], query = "") {
  const search = cleanText(query).toLowerCase();

  if (!search) return [...subjects];

  return subjects.filter(subject =>
    [subject.name, subject.code, subject.description]
      .filter(Boolean)
      .join(" ")
      .toLowerCase()
      .includes(search)
  );
}

/**
 * Sort subjects alphabetically.
 */
export function sortSubjects(subjects = []) {
  return [...subjects].sort((a, b) =>
    a.name.localeCompare(b.name)
  );
}

/**
 * Generate subject statistics.
 */
export function getSubjectStatistics(subjects = []) {
  return {
    total: subjects.length,

    active: subjects.filter(
      subject => subject.status === SUBJECT_STATUS.ACTIVE
    ).length,

    inactive: subjects.filter(
      subject => subject.status === SUBJECT_STATUS.INACTIVE
    ).length,

    nursery: subjects.filter(
      subject => subject.levels?.includes(CLASS_LEVELS.NURSERY)
    ).length,

    primary: subjects.filter(
      subject => subject.levels?.includes(CLASS_LEVELS.PRIMARY)
    ).length,

    secondary: subjects.filter(
      subject => subject.levels?.includes(CLASS_LEVELS.SECONDARY)
    ).length
  };
    }
