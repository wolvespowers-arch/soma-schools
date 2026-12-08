
/* =========================================
   SOMA SCHOOLS — CLASS & STREAM MANAGEMENT
   Supabase-connected version
   ========================================= */

import { supabase, isSupabaseReady } from "./supabase.js";

export const CLASS_LEVELS = {
  NURSERY: "nursery",
  PRIMARY: "primary",
  SECONDARY: "secondary"
};

export const CLASS_STATUS = {
  ACTIVE: "active",
  INACTIVE: "inactive"
};

function checkConnection() {
  const ready =
    typeof isSupabaseReady === "function"
      ? isSupabaseReady()
      : isSupabaseReady;

  if (!ready || !supabase) {
    throw new Error("Supabase is not configured.");
  }
 }

function cleanText(value) {
  return typeof value === "string"
    ? value.trim().replace(/\s+/g, " ")
    : "";
}

function mapClass(row) {
  return {
    id: row.id,
    schoolId: row.school_id,
    academicYearId: row.academic_year_id,
    name: row.name,
    level: row.level,
    description: row.description || "",
    sortOrder: row.sort_order,
    status: row.status,
    createdAt: row.created_at
  };
}

function mapStream(row) {
  return {
    id: row.id,
    schoolId: row.school_id,
    classId: row.class_id,
    name: row.name,
    description: row.description || "",
    capacity: row.capacity,
    status: row.status,
    createdAt: row.created_at
  };
}

/* =========================================
   CLASSES
   ========================================= */

// Load classes belonging to a school.
export async function getClasses(
  schoolId,
  academicYearId = null
) {
  checkConnection();

  if (!schoolId) {
    throw new Error("School is required.");
  }

  let query = supabase
    .from("classes")
    .select("*")
    .eq("school_id", schoolId)
    .order("sort_order")
    .order("name");

  if (academicYearId) {
    query = query.eq("academic_year_id", academicYearId);
  }

  const { data, error } = await query;

  if (error) throw error;

  return (data || []).map(mapClass);
}

// Create a class.
export async function createClass({
  schoolId,
  name,
  level,
  academicYearId,
  description = "",
  sortOrder = 0
}) {
  checkConnection();

  const className = cleanText(name);

  if (!schoolId || !academicYearId || !className) {
    throw new Error(
      "School, academic year and class name are required."
    );
  }

  if (!Object.values(CLASS_LEVELS).includes(level)) {
    throw new Error("Select a valid education level.");
  }

  if (!Number.isInteger(sortOrder) || sortOrder < 0) {
    throw new Error("Sort order must be a non-negative integer.");
  }

  const { data, error } = await supabase
    .from("classes")
    .insert({
      school_id: schoolId,
      academic_year_id: academicYearId,
      name: className,
      level,
      description: cleanText(description) || null,
      sort_order: sortOrder,
      status: CLASS_STATUS.ACTIVE
    })
    .select()
    .single();

  if (error) throw error;

  return mapClass(data);
}

// Update a class.
export async function updateClass(
  classId,
  schoolId,
  updates = {}
) {
  checkConnection();

  const allowedFields = {
    name: "name",
    level: "level",
    academicYearId: "academic_year_id",
    description: "description",
    sortOrder: "sort_order"
  };

  const payload = {};

  for (const [key, column] of Object.entries(allowedFields)) {
    if (Object.prototype.hasOwnProperty.call(updates, key)) {
      payload[column] = updates[key];
    }
  }

  if (payload.name !== undefined) {
    payload.name = cleanText(payload.name);

    if (!payload.name) {
      throw new Error("Class name cannot be empty.");
    }
  }

  if (
    payload.level !== undefined &&
    !Object.values(CLASS_LEVELS).includes(payload.level)
  ) {
    throw new Error("Invalid education level.");
  }

  if (
    payload.sort_order !== undefined &&
    (!Number.isInteger(payload.sort_order) || payload.sort_order < 0)
  ) {
    throw new Error("Invalid sort order.");
  }

  if (!Object.keys(payload).length) {
    throw new Error("No valid changes provided.");
  }

  const { data, error } = await supabase
    .from("classes")
    .update(payload)
    .eq("id", classId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return mapClass(data);
}

// Change class status.
export async function changeClassStatus(
  classId,
  schoolId,
  status
) {
  checkConnection();

  if (!Object.values(CLASS_STATUS).includes(status)) {
    throw new Error("Invalid class status.");
  }

  const { data, error } = await supabase
    .from("classes")
    .update({ status })
    .eq("id", classId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return mapClass(data);
}

// Find a class by ID.
export async function getClass(classId, schoolId) {
  checkConnection();

  const { data, error } = await supabase
    .from("classes")
    .select("*")
    .eq("id", classId)
    .eq("school_id", schoolId)
    .maybeSingle();

  if (error) throw error;

  return data ? mapClass(data) : null;
}

/* =========================================
   STREAMS
   ========================================= */

// Load streams belonging to a school.
export async function getStreams(
  schoolId,
  classId = null
) {
  checkConnection();

  if (!schoolId) {
    throw new Error("School is required.");
  }

  let query = supabase
    .from("streams")
    .select("*")
    .eq("school_id", schoolId)
    .order("name");

  if (classId) {
    query = query.eq("class_id", classId);
  }

  const { data, error } = await query;

  if (error) throw error;

  return (data || []).map(mapStream);
}

// Create a stream.
export async function createStream({
  schoolId,
  classId,
  name,
  description = "",
  capacity = null
}) {
  checkConnection();

  const streamName = cleanText(name);

  if (!schoolId || !classId || !streamName) {
    throw new Error(
      "School, class and stream name are required."
    );
  }

  if (
    capacity !== null &&
    (!Number.isInteger(capacity) || capacity < 1)
  ) {
    throw new Error("Capacity must be a positive whole number.");
  }

  const { data, error } = await supabase
    .from("streams")
    .insert({
      school_id: schoolId,
      class_id: classId,
      name: streamName,
      description: cleanText(description) || null,
      capacity,
      status: CLASS_STATUS.ACTIVE
    })
    .select()
    .single();

  if (error) throw error;

  return mapStream(data);
}

// Update a stream.
export async function updateStream(
  streamId,
  schoolId,
  updates = {}
) {
  checkConnection();

  const allowedFields = {
    name: "name",
    description: "description",
    capacity: "capacity"
  };

  const payload = {};

  for (const [key, column] of Object.entries(allowedFields)) {
    if (Object.prototype.hasOwnProperty.call(updates, key)) {
      payload[column] = updates[key];
    }
  }

  if (payload.name !== undefined) {
    payload.name = cleanText(payload.name);

    if (!payload.name) {
      throw new Error("Stream name cannot be empty.");
    }
  }

  if (
    payload.capacity !== undefined &&
    payload.capacity !== null &&
    (!Number.isInteger(payload.capacity) || payload.capacity < 1)
  ) {
    throw new Error("Invalid stream capacity.");
  }

  if (!Object.keys(payload).length) {
    throw new Error("No valid changes provided.");
  }

  const { data, error } = await supabase
    .from("streams")
    .update(payload)
    .eq("id", streamId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return mapStream(data);
}

// Change stream status.
export async function changeStreamStatus(
  streamId,
  schoolId,
  status
) {
  checkConnection();

  if (!Object.values(CLASS_STATUS).includes(status)) {
    throw new Error("Invalid stream status.");
  }

  const { data, error } = await supabase
    .from("streams")
    .update({ status })
    .eq("id", streamId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return mapStream(data);
}

/* =========================================
   CLASS AND STREAM HELPERS
   ========================================= */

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

export function getClassStreams(streams = [], classId) {
  return streams.filter(stream => stream.classId === classId);
}

export function getClassStudents(students = [], classId) {
  return students.filter(student =>
    student.classId === classId &&
    student.status === "active"
  );
}

export function getClassStatistics(
  classes = [],
  streams = [],
  students = []
) {
  return classes.map(classRecord => {
    const classStreams = getClassStreams(streams, classRecord.id);
    const classStudents = getClassStudents(students, classRecord.id);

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

export function sortClasses(classes = []) {
  return [...classes].sort((a, b) =>
    a.sortOrder - b.sortOrder ||
    a.name.localeCompare(b.name)
  );
}
   
