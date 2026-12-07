
/* =========================================
   SOMA SCHOOLS — ACADEMIC CALENDAR
   Academic years and school terms
   ========================================= */

export const ACADEMIC_YEAR_STATUS = {
  PLANNED: "planned",
  ACTIVE: "active",
  COMPLETED: "completed"
};

export const TERM_STATUS = {
  UPCOMING: "upcoming",
  ACTIVE: "active",
  COMPLETED: "completed"
};

function cleanText(value) {
  return typeof value === "string" ? value.trim() : "";
}

function validDate(value) {
  return (
    typeof value === "string" &&
    /^\d{4}-\d{2}-\d{2}$/.test(value) &&
    !Number.isNaN(Date.parse(`${value}T00:00:00Z`)) &&
    new Date(`${value}T00:00:00Z`).toISOString().slice(0, 10) === value
  );
}

/**
 * Create an academic year.
 */
export function createAcademicYear({
  schoolId,
  name,
  startDate,
  endDate
}) {
  const yearName = cleanText(name);

  if (!schoolId) {
    throw new Error("School is required.");
  }

  if (!yearName) {
    throw new Error("Academic year name is required.");
  }

  if (!validDate(startDate) || !validDate(endDate)) {
    throw new Error("Enter valid academic year dates.");
  }

  if (startDate >= endDate) {
    throw new Error("Academic year must end after it starts.");
  }

  return {
    schoolId,
    name: yearName,
    startDate,
    endDate,
    status: ACADEMIC_YEAR_STATUS.PLANNED,
    createdAt: new Date().toISOString()
  };
}

/**
 * Validate an academic year.
 */
export function validateAcademicYear(
  year,
  existingYears = [],
  excludeYearId = null
) {
  const errors = [];

  if (!year.schoolId) errors.push("School is required.");
  if (!cleanText(year.name)) errors.push("Year name is required.");

  if (!validDate(year.startDate) || !validDate(year.endDate)) {
    errors.push("Invalid academic year dates.");
  } else if (year.startDate >= year.endDate) {
    errors.push("End date must be after start date.");
  }

  const duplicate = existingYears.some(item =>
    item.id !== excludeYearId &&
    item.schoolId === year.schoolId &&
    item.name.toLowerCase() === year.name.trim().toLowerCase()
  );

  if (duplicate) {
    errors.push("This academic year already exists.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Create a term within an academic year.
 */
export function createTerm({
  schoolId,
  academicYearId,
  name,
  startDate,
  endDate,
  termNumber
}) {
  const termName = cleanText(name);

  if (!schoolId || !academicYearId) {
    throw new Error("School and academic year are required.");
  }

  if (!termName) {
    throw new Error("Term name is required.");
  }

  if (
    !Number.isInteger(termNumber) ||
    termNumber < 1
  ) {
    throw new Error("Term number must be a positive whole number.");
  }

  if (!validDate(startDate) || !validDate(endDate)) {
    throw new Error("Enter valid term dates.");
  }

  if (startDate >= endDate) {
    throw new Error("Term must end after it starts.");
  }

  return {
    schoolId,
    academicYearId,
    name: termName,
    termNumber,
    startDate,
    endDate,
    status: TERM_STATUS.UPCOMING,
    createdAt: new Date().toISOString()
  };
}

/**
 * Validate a term against its academic year.
 */
export function validateTerm(
  term,
  academicYear,
  existingTerms = [],
  excludeTermId = null
) {
  const errors = [];

  if (!term.schoolId || !term.academicYearId) {
    errors.push("School and academic year are required.");
  }

  if (!cleanText(term.name)) {
    errors.push("Term name is required.");
  }

  if (!validDate(term.startDate) || !validDate(term.endDate)) {
    errors.push("Invalid term dates.");
  } else if (term.startDate >= term.endDate) {
    errors.push("Term end date must be after its start date.");
  }

  if (
    !Number.isInteger(term.termNumber) ||
    term.termNumber < 1
  ) {
    errors.push("Invalid term number.");
  }

  if (academicYear) {
    if (term.schoolId !== academicYear.schoolId) {
      errors.push("Term and academic year must belong to the same school.");
    }

    if (term.academicYearId !== academicYear.id) {
      errors.push("Incorrect academic year.");
    }

    if (
      validDate(term.startDate) &&
      validDate(term.endDate) &&
      (
        term.startDate < academicYear.startDate ||
        term.endDate > academicYear.endDate
      )
    ) {
      errors.push("Term dates must fall within the academic year.");
    }
  } else {
    errors.push("Academic year record was not found.");
  }

  const duplicate = existingTerms.some(item =>
    item.id !== excludeTermId &&
    item.academicYearId === term.academicYearId &&
    (
      item.termNumber === term.termNumber ||
      item.name.trim().toLowerCase() === term.name.trim().toLowerCase()
    )
  );

  if (duplicate) {
    errors.push("This term number or name already exists in the year.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Get the term covering a particular date.
 */
export function getTermForDate(terms = [], date) {
  if (!validDate(date)) return null;

  return terms.find(term =>
    date >= term.startDate &&
    date <= term.endDate
  ) || null;
}

/**
 * Get the current academic year for a school.
 */
export function getAcademicYearForDate(years = [], schoolId, date) {
  if (!validDate(date)) return null;

  return years.find(year =>
    year.schoolId === schoolId &&
    date >= year.startDate &&
    date <= year.endDate
  ) || null;
}

/**
 * Sort academic years chronologically.
 */
export function sortAcademicYears(years = []) {
  return [...years].sort((a, b) =>
    a.startDate.localeCompare(b.startDate)
  );
}

/**
 * Sort terms by term number.
 */
export function sortTerms(terms = []) {
  return [...terms].sort(
    (a, b) => a.termNumber - b.termNumber
  );
}

/**
 * Update academic year status.
 */
export function changeAcademicYearStatus(year, status) {
  if (!year?.id) {
    throw new Error("Valid academic year is required.");
  }

  if (!Object.values(ACADEMIC_YEAR_STATUS).includes(status)) {
    throw new Error("Invalid academic year status.");
  }

  return {
    ...year,
    status,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Update term status.
 */
export function changeTermStatus(term, status) {
  if (!term?.id) {
    throw new Error("Valid term is required.");
  }

  if (!Object.values(TERM_STATUS).includes(status)) {
    throw new Error("Invalid term status.");
  }

  return {
    ...term,
    status,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Generate academic calendar statistics.
 */
export function getCalendarStatistics(years = [], terms = []) {
  return {
    totalYears: years.length,
    activeYears: years.filter(
      year => year.status === ACADEMIC_YEAR_STATUS.ACTIVE
    ).length,
    completedYears: years.filter(
      year => year.status === ACADEMIC_YEAR_STATUS.COMPLETED
    ).length,
    totalTerms: terms.length,
    activeTerms: terms.filter(
      term => term.status === TERM_STATUS.ACTIVE
    ).length,
    upcomingTerms: terms.filter(
      term => term.status === TERM_STATUS.UPCOMING
    ).length,
    completedTerms: terms.filter(
      term => term.status === TERM_STATUS.COMPLETED
    ).length
  };
}
