
/* =========================================
   SOMA SCHOOLS — ASSESSMENT ENGINE
   Assessment creation and mark management
   ========================================= */

export const ASSESSMENT_TYPES = {
  BEGINNING_OF_TERM: "beginning_of_term",
  MID_TERM: "mid_term",
  END_OF_TERM: "end_of_term",
  MOCK: "mock",
  CONTINUOUS: "continuous",
  FINAL: "final",
  PRACTICAL: "practical"
};

export const MARK_STATUSES = {
  MARKED: "marked",
  ABSENT: "absent",
  EXEMPT: "exempt",
  MISSING: "missing"
};

/**
 * Create an assessment definition.
 */

export function createAssessment({
  title,
  schoolId,
  classId,
  academicYearId,
  termId,
  assessmentType,
  subjects = [],
  maxScore = 100,
  date = new Date().toISOString().slice(0, 10)
}) {
  if (!title?.trim()) {
    throw new Error("Assessment title is required.");
  }

  if (!schoolId || !classId) {
    throw new Error("A school and class must be selected.");
  }

  if (!academicYearId || !termId) {
    throw new Error("Academic year and term are required.");
  }

  if (!Object.values(ASSESSMENT_TYPES).includes(assessmentType)) {
    throw new Error("Invalid assessment type.");
  }

  if (!Array.isArray(subjects) || subjects.length === 0) {
    throw new Error("Select at least one subject.");
  }

  if (
    !Number.isFinite(maxScore) ||
    maxScore <= 0
  ) {
    throw new Error("Maximum score must be greater than zero.");
  }

  const subjectIds = subjects.map(subject => subject.id);

  if (
    subjectIds.some(id => !id) ||
    new Set(subjectIds).size !== subjectIds.length
  ) {
    throw new Error("Subjects must have unique valid IDs.");
  }

  return {
    title: title.trim(),
    schoolId,
    classId,
    academicYearId,
    termId,
    assessmentType,
    subjects,
    maxScore,
    date,
    status: "draft",
    createdAt: new Date().toISOString()
  };
}

/**
 * Validate an individual student's mark.
 */

export function validateMark(score, maxScore = 100) {
  if (
    score === null ||
    score === undefined ||
    score === ""
  ) {
    return {
      valid: false,
      status: MARK_STATUSES.MISSING,
      message: "Mark has not been entered."
    };
  }

  const numericScore = Number(score);

  if (
    !Number.isFinite(numericScore) ||
    !Number.isFinite(maxScore) ||
    maxScore <= 0
  ) {
    return {
      valid: false,
      status: MARK_STATUSES.MISSING,
      message: "Invalid mark or maximum score."
    };
  }

  if (numericScore < 0 || numericScore > maxScore) {
    return {
      valid: false,
      status: MARK_STATUSES.MISSING,
      message: `Mark must be between 0 and ${maxScore}.`
    };
  }

  return {
    valid: true,
    status: MARK_STATUSES.MARKED,
    score: numericScore,
    maxScore
  };
}

/**
 * Create a mark entry.
 */

export function createMarkEntry({
  studentId,
  subjectId,
  score,
  maxScore = 100,
  status = MARK_STATUSES.MARKED,
  comment = ""
}) {
  if (!studentId || !subjectId) {
    throw new Error("Student and subject are required.");
  }

  if (!Object.values(MARK_STATUSES).includes(status)) {
    throw new Error("Invalid mark status.");
  }

  if (status === MARK_STATUSES.MARKED) {
    const result = validateMark(score, maxScore);

    if (!result.valid) {
      throw new Error(result.message);
    }

    return {
      studentId,
      subjectId,
      score: result.score,
      maxScore: result.maxScore,
      status,
      comment: comment.trim()
    };
  }

  return {
    studentId,
    subjectId,
    score: null,
    maxScore,
    status,
    comment: comment.trim()
  };
}

/**
 * Calculate a student's assessment summary.
 * Only marked subjects contribute to the total.
 */

export function calculateAssessmentSummary(entries = []) {
  const markedEntries = entries.filter(
    entry => entry.status === MARK_STATUSES.MARKED
  );

  const totalMarks = markedEntries.reduce(
    (total, entry) => total + Number(entry.score),
    0
  );

  const totalPossible = markedEntries.reduce(
    (total, entry) => total + Number(entry.maxScore),
    0
  );

  const averagePercentage =
    totalPossible > 0
      ? Number(((totalMarks / totalPossible) * 100).toFixed(2))
      : null;

  return {
    totalMarks,
    totalPossible,
    averagePercentage,
    subjectsMarked: markedEntries.length,
    subjectsAbsent: entries.filter(
      entry => entry.status === MARK_STATUSES.ABSENT
    ).length,
    subjectsExempt: entries.filter(
      entry => entry.status === MARK_STATUSES.EXEMPT
    ).length,
    subjectsMissing: entries.filter(
      entry => entry.status === MARK_STATUSES.MISSING
    ).length
  };
}

/**
 * Validate that an assessment has complete marks.
 */

export function checkAssessmentCompleteness(
  entries = [],
  expectedStudentCount = 0,
  expectedSubjectCount = 0
) {
  const expectedEntries =
    expectedStudentCount * expectedSubjectCount;

  const missingEntries = entries.filter(
    entry =>
      !Object.values(MARK_STATUSES).includes(entry.status) ||
      entry.status === MARK_STATUSES.MISSING
  );

  return {
    complete:
      entries.length === expectedEntries &&
      missingEntries.length === 0,
    expectedEntries,
    actualEntries: entries.length,
    missingEntries: missingEntries.length
  };
}

/**
 * Rank students by total marks.
 * Students with equal totals receive equal ranks.
 */

export function rankStudents(students = []) {
  const sorted = [...students].sort(
    (a, b) => b.totalMarks - a.totalMarks
  );

  let previousScore = null;
  let currentRank = 0;

  return sorted.map((student, index) => {
    if (student.totalMarks !== previousScore) {
      currentRank = index + 1;
      previousScore = student.totalMarks;
    }

    return {
      ...student,
      rank: currentRank
    };
  });
      }
      
