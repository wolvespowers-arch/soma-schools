
import { supabase, isSupabaseReady } from "./supabase.js";

function checkConnection() {
  if (!(typeof isSupabaseReady === "function" ? isSupabaseReady() : isSupabaseReady) || !supabase) {
    throw new Error("Supabase is not configured.");
  }
}

function cleanText(value) {
  return String(value ?? "").trim();
}

function validateRequired(data, fields) {
  for (const field of fields) {
    if (!data[field]) {
      throw new Error(`${field.replaceAll("_", " ")} is required.`);
    }
  }
}

const REPORT_STATUSES = [
  "draft",
  "reviewed",
  "published"
];

const RESULT_STATUSES = [
  "available",
  "absent",
  "exempt",
  "missing",
  "developmental"
];

// Get reports for a school.
export async function getReportCards({
  schoolId,
  classId = null,
  academicYearId = null,
  termId = null,
  status = null
}) {
  checkConnection();

  if (!schoolId) {
    throw new Error("School ID is required.");
  }

  let query = supabase
    .from("report_cards")
    .select(`
      *,
      report_card_subjects (*)
    `)
    .eq("school_id", schoolId);

  if (classId) query = query.eq("class_id", classId);
  if (academicYearId) {
    query = query.eq("academic_year_id", academicYearId);
  }
  if (termId) query = query.eq("term_id", termId);
  if (status) {
    if (!REPORT_STATUSES.includes(status)) {
      throw new Error("Invalid report status.");
    }
    query = query.eq("status", status);
  }

  const { data, error } = await query.order(
    "created_at",
    { ascending: false }
  );

  if (error) throw error;

  return data || [];
}

// Get one report card.
export async function getReportCard(reportCardId, schoolId) {
  checkConnection();

  if (!reportCardId || !schoolId) {
    throw new Error("Report ID and school ID are required.");
  }

  const { data, error } = await supabase
    .from("report_cards")
    .select(`
      *,
      report_card_subjects (*)
    `)
    .eq("id", reportCardId)
    .eq("school_id", schoolId)
    .single();

  if (error) throw error;

  return data;
}

// Create a report card.
export async function createReportCard(report) {
  checkConnection();

  const payload = {
    school_id: report.school_id,
    student_id: report.student_id,
    class_id: report.class_id,
    academic_year_id: report.academic_year_id,
    term_id: report.term_id,
    grading_profile_id: report.grading_profile_id || null,
    report_title: cleanText(report.report_title),
    generated_by: report.generated_by || null,
    status: "draft"
  };

  validateRequired(payload, [
    "school_id",
    "student_id",
    "class_id",
    "academic_year_id",
    "term_id",
    "report_title"
  ]);

  const { data, error } = await supabase
    .from("report_cards")
    .insert(payload)
    .select()
    .single();

  if (error) throw error;

  return data;
}

// Update report details and comments.
export async function updateReportCard(reportCardId, schoolId, updates) {
  checkConnection();

  if (!reportCardId || !schoolId) {
    throw new Error("Report ID and school ID are required.");
  }

  const allowedFields = [
    "report_title",
    "overall_score",
    "overall_average",
    "total_points",
    "aggregate",
    "division",
    "teacher_comment",
    "head_teacher_comment"
  ];

  const payload = {};

  for (const field of allowedFields) {
    if (Object.prototype.hasOwnProperty.call(updates, field)) {
      payload[field] =
        typeof updates[field] === "string"
          ? cleanText(updates[field])
          : updates[field];
    }
  }

  if (!Object.keys(payload).length) {
    throw new Error("No valid report updates were provided.");
  }

  const { data, error } = await supabase
    .from("report_cards")
    .update(payload)
    .eq("id", reportCardId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  return data;
}

// Save or update report subject results.
export async function saveReportCardSubjects(
  reportCardId,
  schoolId,
  subjects
) {
  checkConnection();

  if (!reportCardId || !schoolId) {
    throw new Error("Report ID and school ID are required.");
  }

  if (!Array.isArray(subjects) || subjects.length === 0) {
    throw new Error("Add at least one subject result.");
  }

  const payload = subjects.map((subject, index) => {
    const resultStatus = subject.result_status || "available";

    if (!RESULT_STATUSES.includes(resultStatus)) {
      throw new Error("Invalid subject result status.");
    }

    return {
      school_id: schoolId,
      report_card_id: reportCardId,
      subject_name: cleanText(subject.subject_name),
      subject_code: cleanText(subject.subject_code) || null,
      score: subject.score ?? null,
      max_score: subject.max_score ?? null,
      grade_label: subject.grade_label ?? null,
      points: subject.points ?? null,
      aggregate_points: subject.aggregate_points ?? null,
      result_status: resultStatus,
      teacher_comment: cleanText(subject.teacher_comment) || null,
      sort_order: subject.sort_order ?? index
    };
  });

  for (const subject of payload) {
    if (!subject.subject_name) {
      throw new Error("Every subject must have a name.");
    }

    if (
      subject.result_status === "available" &&
      subject.score !== null &&
      subject.max_score !== null &&
      (
        !Number.isFinite(Number(subject.score)) ||
        !Number.isFinite(Number(subject.max_score)) ||
        Number(subject.score) < 0 ||
        Number(subject.max_score) <= 0 ||
        Number(subject.score) > Number(subject.max_score)
      )
    ) {
      throw new Error(
        `Invalid marks for ${subject.subject_name}.`
      );
    }
  }

  const { data, error } = await supabase
    .from("report_card_subjects")
    .upsert(payload, {
      onConflict: "school_id,report_card_id,subject_name"
    })
    .select();

  if (error) throw error;

  return data || [];
}

// Change report status and record the action.
async function changeReportStatus(
  reportCardId,
  schoolId,
  status,
  action,
  notes = null
) {
  checkConnection();

  if (!reportCardId || !schoolId) {
    throw new Error("Report ID and school ID are required.");
  }

  if (!REPORT_STATUSES.includes(status)) {
    throw new Error("Invalid report status.");
  }

  const updates = { status };

  if (status === "published") {
    updates.published_at = new Date().toISOString();
  }

  if (status !== "published") {
    updates.published_at = null;
  }

  const { data, error } = await supabase
    .from("report_cards")
    .update(updates)
    .eq("id", reportCardId)
    .eq("school_id", schoolId)
    .select()
    .single();

  if (error) throw error;

  const { error: historyError } = await supabase
    .from("report_publication_history")
    .insert({
      school_id: schoolId,
      report_card_id: reportCardId,
      action,
      notes: cleanText(notes) || null
    });

  if (historyError) {
    console.error("Report history recording failed:", historyError);
    throw new Error(
      "Report status changed, but its history could not be recorded."
    );
  }

  return data;
}

// Mark a report as reviewed.
export async function reviewReportCard(
  reportCardId,
  schoolId,
  notes = null
) {
  return changeReportStatus(
    reportCardId,
    schoolId,
    "reviewed",
    "revised",
    notes
  );
}

// Publish a report.
export async function publishReportCard(
  reportCardId,
  schoolId,
  notes = null
) {
  return changeReportStatus(
    reportCardId,
    schoolId,
    "published",
    "published",
    notes
  );
}

// Unpublish a report back to reviewed status.
export async function unpublishReportCard(
  reportCardId,
  schoolId,
  notes = null
) {
  return changeReportStatus(
    reportCardId,
    schoolId,
    "reviewed",
    "unpublished",
    notes
  );
}

// Get publication history.
export async function getReportPublicationHistory(
  reportCardId,
  schoolId
) {
  checkConnection();

  const { data, error } = await supabase
    .from("report_publication_history")
    .select("*")
    .eq("report_card_id", reportCardId)
    .eq("school_id", schoolId)
    .order("created_at", { ascending: false });

  if (error) throw error;

  return data || [];
  }
