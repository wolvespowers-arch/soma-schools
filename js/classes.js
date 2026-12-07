
/* =========================================
   SOMA SCHOOLS — CLASS & STREAM MANAGEMENT
   ========================================= */

export const CLASS_LEVELS = {
  NURSERY: "nursery",
  PRIMARY: "primary",
  SECONDARY: "secondary"
};

export const CLASS_STATUS = {
  ACTIVE: "active",
  INACTIVE: "inactive"
};

/**
 * Clean text values.
 */
function cleanText(value) {
  return typeof value === "string"
    ? value.trim().replace(/\s+/g, " ")
    : "";
}

/**
 * Create a class.
 */
export function createClass({
  schoolId,
  name,
  level,
  academicYearId,
  description = "",
  sortOrder = 0
}) {
  const className = cleanText(name);

  if (!schoolId) {
    throw new Error("School is required.");
  }

  if (!className) {
    throw new Error("Class name is required.");
  }

  if (!Object.values(CLASS_LEVELS).includes(level)) {
    throw new Error("Select a valid education level.");
  }

  if (!academicYearId) {
    throw new Error("Academic year is required.");
  }

  if (!Number.isInteger(sortOrder) || sortOrder < 0) {
    throw new Error("Sort order must be a non-negative integer.");
  }

  return {
    schoolId,
    name: className,
    level,
    academicYearId,
    description: cleanText(description),
    sortOrder,
    status: CLASS_STATUS.ACTIVE,
    createdAt: new Date().toISOString()
  };
}

/**
 * Check for duplicate class names within
 * the same school and academic year.
 */
export function isClassNameTaken(
  name,
  classes = [],
  schoolId,
  academicYearId,
  excludeClassId = null
) {
  const target = cleanText(name).toLowerCase();

  return classes.some(item =>
    item.id !== excludeClassId &&
    item.schoolId === schoolId &&
    item.academicYearId === academicYearId &&
    item.name?.trim().toLowerCase() === target
  );
}

/**
 * Validate a class record.
 */
export function validateClass(
  classRecord,
  existingClasses = [],
  excludeClassId = null
) {
  const errors = [];

  if (!classRecord.schoolId) {
    errors.push("School is required.");
  }

  if (!cleanText(classRecord.name)) {
    errors.push("Class name is required.");
  }

  if (!Object.values(CLASS_LEVELS).includes(classRecord.level)) {
    errors.push("Invalid education level.");
  }

  if (!classRecord.academicYearId) {
    errors.push("Academic year is required.");
  }

  if (
    isClassNameTaken(
      classRecord.name,
      existingClasses,
      classRecord.schoolId,
      classRecord.academicYearId,
      excludeClassId
    )
  ) {
    errors.push("This class already exists for this academic year.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Create a stream within a class.
 */
export function createStream({
  schoolId,
  classId,
  name,
  description = "",
  capacity = null
}) {
  const streamName = cleanText(name);

  if (!schoolId || !classId) {
    throw new Error("School and class are required.");
  }

  if (!streamName) {
    throw new Error("Stream name is required.");
  }

  if (
    capacity !== null &&
    (!Number.isInteger(capacity) || capacity < 1)
  ) {
    throw new Error("Capacity must be a positive whole number.");
  }

  return {
    schoolId,
    classId,
    name: streamName,
    description: cleanText(description),
    capacity,
    status: CLASS_STATUS.ACTIVE,
    createdAt: new Date().toISOString()
  };
}

/**
 * Check for duplicate stream names within a class.
 */
export function isStreamNameTaken(
  name,
  streams = [],
  classId,
  excludeStreamId = null
) {
  const target = cleanText(name).toLowerCase();

  return streams.some(stream =>
    stream.id !== excludeStreamId &&
    stream.classId === classId &&
    stream.name?.trim().toLowerCase() === target
  );
}

/**
 * Validate stream details.
 */
export function validateStream(
  stream,
  existingStreams = [],
  excludeStreamId = null
) {
  const errors = [];

  if (!stream.schoolId) {
    errors.push("School is required.");
  }

  if (!stream.classId) {
    errors.push("Class is required.");
  }

  if (!cleanText(stream.name)) {
    errors.push("Stream name is required.");
  }

  if (
    stream.capacity !== null &&
    stream.capacity !== undefined &&
    (!Number.isInteger(stream.capacity) || stream.capacity < 1)
  ) {
    errors.push("Invalid stream capacity.");
  }

  if (
    isStreamNameTaken(
      stream.name,
      existingStreams,
      stream.classId,
      excludeStreamId
    )
  ) {
    errors.push("This stream already exists in this class.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Filter classes.
 */
export function filterClasses(
  classes = [],
  {
    schoolId = null,
    level = null,
    academicYearId = null,
    status = null
  } = {}
) {
  return classes.filter(item => {
    if (schoolId && item.schoolId !== schoolId) return false;
    if (level && item.level !== level) return false;
    if (academicYearId && item.academicYearId !== academicYearId) return false;
    if (status && item.status !== status) return false;

    return true;
  });
}

/**
 * Get streams belonging to a class.
 */
export function getClassStreams(streams = [], classId) {
  return streams.filter(stream => stream.classId === classId);
}

/**
 * Get students belonging to a class.
 */
export function getClassStudents(students = [], classId) {
  return students.filter(student =>
    student.classId === classId &&
    student.status === "active"
  );
}

/**
 * Calculate class statistics.
 */
export function getClassStatistics(
  classes = [],
  streams = [],
  students = []
) {
  return classes.map(classRecord => {
    const classStreams = getClassStreams(
      streams,
      classRecord.id
    );

    const classStudents = getClassStudents(
      students,
      classRecord.id
    );

    return {
      classId: classRecord.id,
      className: classRecord.name,
      level: classRecord.level,
      totalStreams: classStreams.length,
      totalStudents: classStudents.length,
      active: classRecord.status === CLASS_STATUS.ACTIVE
    };
  });
}

/**
 * Change class status.
 */
export function changeClassStatus(classRecord, status) {
  if (!classRecord?.id) {
    throw new Error("Valid class record is required.");
  }

  if (!Object.values(CLASS_STATUS).includes(status)) {
    throw new Error("Invalid class status.");
  }

  return {
    ...classRecord,
    status,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Change stream status.
 */
export function changeStreamStatus(stream, status) {
  if (!stream?.id) {
    throw new Error("Valid stream record is required.");
  }

  if (!Object.values(CLASS_STATUS).includes(status)) {
    throw new Error("Invalid stream status.");
  }

  return {
    ...stream,
    status,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Sort classes by configured order.
 */
export function sortClasses(classes = []) {
  return [...classes].sort((a, b) =>
    a.sortOrder - b.sortOrder ||
    a.name.localeCompare(b.name)
  );
}
