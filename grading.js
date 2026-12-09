
/* =========================================
   SOMA SCHOOLS — GRADING ENGINE
   Configurable grading for different schools
   ========================================= */

/**
 * Validate a school's grading bands.
 *
 * Each band has:
 * {
 *   min: 80,
 *   max: 100,
 *   label: "A",
 *   points: 1
 * }
 */

export function validateGradeBands(bands, maxScore = 100) {
  const errors = [];

  if (!Array.isArray(bands) || bands.length === 0) {
    return {
      valid: false,
      errors: ["At least one grading band is required."]
    };
  }

  if (!Number.isFinite(maxScore) || maxScore <= 0) {
    return {
      valid: false,
      errors: ["Maximum score must be greater than zero."]
    };
  }

  const sorted = [...bands].sort(
    (a, b) => Number(a.min) - Number(b.min)
  );

  for (let i = 0; i < sorted.length; i++) {
    const band = sorted[i];

    if (
      !Number.isFinite(band.min) ||
      !Number.isFinite(band.max)
    ) {
      errors.push(`Band ${i + 1} has invalid score boundaries.`);
      continue;
    }

    if (band.min < 0 || band.max > maxScore) {
      errors.push(`Band ${i + 1} is outside the allowed score range.`);
    }

    if (band.min > band.max) {
      errors.push(`Band ${i + 1} has an invalid score range.`);
    }

    if (!String(band.label || "").trim()) {
      errors.push(`Band ${i + 1} needs a grade label.`);
    }

    if (
      band.points !== undefined &&
      (!Number.isFinite(band.points) || band.points < 0)
    ) {
      errors.push(`Band ${i + 1} has invalid grade points.`);
    }

    if (i > 0) {
      const previous = sorted[i - 1];

      if (band.min <= previous.max) {
        errors.push(
          `Bands ${i} and ${i + 1} overlap or have duplicate boundaries.`
        );
      } else if (band.min > previous.max + 1e-9) {
        errors.push(
          `There is a gap between bands ${i} and ${i + 1}.`
        );
      }
    }
  }

  if (
    sorted[0].min !== 0 ||
    sorted[sorted.length - 1].max !== maxScore
  ) {
    errors.push(
      "Grading bands must cover the full range from zero to the maximum score."
    );
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Find the grade for a score using a school's
 * configured grading bands.
 */

export function calculateGrade(
  score,
  bands,
  maxScore = 100
) {
  if (
    score === null ||
    score === undefined ||
    score === ""
  ) {
    return {
      status: "missing",
      label: null,
      points: null
    };
  }

  const numericScore = Number(score);

  if (
    !Number.isFinite(numericScore) ||
    numericScore < 0 ||
    numericScore > maxScore
  ) {
    throw new Error("The score is outside the allowed range.");
  }

  const validation = validateGradeBands(bands, maxScore);

  if (!validation.valid) {
    throw new Error(validation.errors.join(" "));
  }

  const band = bands.find(
    item =>
      numericScore >= item.min &&
      numericScore <= item.max
  );

  if (!band) {
    throw new Error("No grading band matches this score.");
  }

  return {
    status: "graded",
    label: band.label,
    points: band.points ?? null,
    score: numericScore
  };
}

/**
 * Calculate a percentage from a score.
 */

export function calculatePercentage(score, maxScore) {
  if (
    score === null ||
    score === undefined ||
    score === ""
  ) {
    return null;
  }

  if (
    !Number.isFinite(Number(score)) ||
    !Number.isFinite(Number(maxScore)) ||
    Number(maxScore) <= 0
  ) {
    throw new Error("Invalid score or maximum score.");
  }

  if (Number(score) < 0 || Number(score) > Number(maxScore)) {
    throw new Error("Score is outside the allowed range.");
  }

  return Number(
    ((Number(score) / Number(maxScore)) * 100).toFixed(2)
  );
}

/**
 * Calculate the total of available marks.
 * Missing, absent and exempt entries are not treated as zero.
 */

export function calculateTotal(entries = []) {
  const included = entries.filter(entry =>
    entry.status === "marked" &&
    Number.isFinite(Number(entry.score))
  );

  return {
    total: included.reduce(
      (sum, entry) => sum + Number(entry.score),
      0
    ),
    entriesCounted: included.length,
    entriesExcluded: entries.length - included.length
  };
}

/**
 * Calculate a student's average percentage.
 * Only valid marked entries are included.
 */

export function calculateAverage(entries = []) {
  const percentages = entries
    .filter(entry =>
      entry.status === "marked" &&
      Number.isFinite(Number(entry.score)) &&
      Number.isFinite(Number(entry.maxScore)) &&
      Number(entry.maxScore) > 0 &&
      Number(entry.score) >= 0 &&
      Number(entry.score) <= Number(entry.maxScore)
    )
    .map(entry =>
      (Number(entry.score) / Number(entry.maxScore)) * 100
    );

  if (percentages.length === 0) {
    return null;
  }

  const average =
    percentages.reduce((sum, value) => sum + value, 0) /
    percentages.length;

  return Number(average.toFixed(2));
    }
