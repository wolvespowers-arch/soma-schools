
/* =========================================
   SOMA SCHOOLS — ACADEMIC STRUCTURE
   ========================================= */

export const SCHOOL_LEVELS = {
  NURSERY: "nursery",
  PRIMARY: "primary",
  SECONDARY: "secondary"
};

export const ASSESSMENT_MODELS = {
  DEVELOPMENTAL: "developmental",
  PRIMARY_MARKS: "primary_marks",
  COMPETENCY: "competency",
  TRADITIONAL_GRADES: "traditional_grades"
};

export const ACADEMIC_LEVEL_CONFIG = {
  nursery: {
    label: "Nursery",
    assessmentModels: [
      ASSESSMENT_MODELS.DEVELOPMENTAL
    ],
    usesAggregates: false,
    usesDivisions: false,
    supportsObservations: true,
    supportsCompetencies: true
  },

  primary: {
    label: "Primary",
    assessmentModels: [
      ASSESSMENT_MODELS.PRIMARY_MARKS
    ],
    usesAggregates: true,
    usesDivisions: true,
    supportsObservations: true,
    supportsCompetencies: false
  },

  secondary: {
    label: "Secondary",
    assessmentModels: [
      ASSESSMENT_MODELS.COMPETENCY,
      ASSESSMENT_MODELS.TRADITIONAL_GRADES
    ],
    usesAggregates: false,
    usesDivisions: false,
    supportsObservations: true,
    supportsCompetencies: true
  }
};

/**
 * Get configuration for a school level.
 */
export function getAcademicLevel(level) {
  return ACADEMIC_LEVEL_CONFIG[level] || null;
}

/**
 * Check whether a school level is supported.
 */
export function isValidSchoolLevel(level) {
  return Object.prototype.hasOwnProperty.call(
    ACADEMIC_LEVEL_CONFIG,
    level
  );
}

/**
 * Get assessment models available for a level.
 */
export function getAssessmentModels(level) {
  const config = getAcademicLevel(level);

  return config ? config.assessmentModels : [];
}

/**
 * Check whether a level supports a particular model.
 */
export function supportsAssessmentModel(level, model) {
  return getAssessmentModels(level).includes(model);
}

/**
 * Get the academic level display name.
 */
export function getAcademicLevelLabel(level) {
  return getAcademicLevel(level)?.label || "Unknown level";
}
