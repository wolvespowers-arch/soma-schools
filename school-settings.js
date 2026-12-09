
/* =========================================
   SOMA SCHOOLS — SCHOOL SETTINGS
   School identity and configuration
   ========================================= */

export const DEFAULT_SCHOOL_SETTINGS = {
  country: "Uganda",
  currency: "UGX",
  timezone: "Africa/Kampala",
  academicLevel: "primary",
  gradingProfileId: null,
  reportSettings: {
    showSchoolLogo: true,
    showAdmissionNumber: true,
    showPosition: true,
    showTeacherComment: true,
    showHeadTeacherComment: true
  },
  preferences: {
    defaultLanguage: "en",
    theme: "light",
    notificationsEnabled: true
  }
};

export const SCHOOL_THEMES = {
  LIGHT: "light",
  DARK: "dark",
  SYSTEM: "system"
};

const ALLOWED_LEVELS = [
  "nursery",
  "primary",
  "secondary"
];

function cleanText(value) {
  return typeof value === "string"
    ? value.trim().replace(/\s+/g, " ")
    : "";
}

/**
 * Create default settings for a school.
 */
export function createSchoolSettings(schoolId) {
  if (!schoolId) {
    throw new Error("School ID is required.");
  }

  return {
    schoolId,
    ...DEFAULT_SCHOOL_SETTINGS,
    reportSettings: {
      ...DEFAULT_SCHOOL_SETTINGS.reportSettings
    },
    preferences: {
      ...DEFAULT_SCHOOL_SETTINGS.preferences
    },
    updatedAt: new Date().toISOString()
  };
}

/**
 * Validate school identity details.
 */
export function validateSchoolProfile(profile) {
  const errors = [];

  if (!profile?.id) {
    errors.push("School ID is required.");
  }

  if (!cleanText(profile?.name)) {
    errors.push("School name is required.");
  }

  if (
    profile?.email &&
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(profile.email.trim())
  ) {
    errors.push("Invalid school email address.");
  }

  if (
    profile?.website &&
    !/^https?:\/\/\S+$/i.test(profile.website.trim())
  ) {
    errors.push("Website must start with http:// or https://.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
}

/**
 * Update school identity details.
 */
export function updateSchoolProfile(profile, updates = {}) {
  if (!profile?.id) {
    throw new Error("Valid school profile is required.");
  }

  const allowedFields = [
    "name",
    "address",
    "district",
    "region",
    "phone",
    "email",
    "website",
    "logoUrl",
    "motto"
  ];

  const result = { ...profile };

  for (const field of allowedFields) {
    if (Object.prototype.hasOwnProperty.call(updates, field)) {
      result[field] =
        typeof updates[field] === "string"
          ? cleanText(updates[field])
          : updates[field];
    }
  }

  const validation = validateSchoolProfile(result);

  if (!validation.valid) {
    throw new Error(validation.errors.join(" "));
  }

  result.updatedAt = new Date().toISOString();

  return result;
}

/**
 * Update academic preferences.
 */
export function updateAcademicPreferences(settings, updates = {}) {
  if (!settings?.schoolId) {
    throw new Error("School settings are required.");
  }

  const next = { ...settings };

  if (updates.academicLevel !== undefined) {
    if (!ALLOWED_LEVELS.includes(updates.academicLevel)) {
      throw new Error("Invalid academic level.");
    }

    next.academicLevel = updates.academicLevel;
  }

  if (updates.gradingProfileId !== undefined) {
    next.gradingProfileId = updates.gradingProfileId;
  }

  return {
    ...next,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Update report preferences.
 */
export function updateReportSettings(settings, updates = {}) {
  if (!settings?.schoolId) {
    throw new Error("School settings are required.");
  }

  const allowed = [
    "showSchoolLogo",
    "showAdmissionNumber",
    "showPosition",
    "showTeacherComment",
    "showHeadTeacherComment"
  ];

  const reportSettings = {
    ...settings.reportSettings
  };

  for (const field of allowed) {
    if (updates[field] !== undefined) {
      if (typeof updates[field] !== "boolean") {
        throw new Error(`${field} must be true or false.`);
      }

      reportSettings[field] = updates[field];
    }
  }

  return {
    ...settings,
    reportSettings,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Update user-interface preferences.
 */
export function updateSchoolPreferences(settings, updates = {}) {
  if (!settings?.schoolId) {
    throw new Error("School settings are required.");
  }

  const preferences = {
    ...settings.preferences
  };

  if (updates.theme !== undefined) {
    if (!Object.values(SCHOOL_THEMES).includes(updates.theme)) {
      throw new Error("Invalid theme.");
    }

    preferences.theme = updates.theme;
  }

  if (updates.defaultLanguage !== undefined) {
    preferences.defaultLanguage = cleanText(
      updates.defaultLanguage
    );

    if (!preferences.defaultLanguage) {
      throw new Error("Language cannot be empty.");
    }
  }

  if (updates.notificationsEnabled !== undefined) {
    if (typeof updates.notificationsEnabled !== "boolean") {
      throw new Error("Notification preference must be true or false.");
    }

    preferences.notificationsEnabled = updates.notificationsEnabled;
  }

  return {
    ...settings,
    preferences,
    updatedAt: new Date().toISOString()
  };
}

/**
 * Merge saved settings with default settings.
 */
export function mergeSchoolSettings(savedSettings = {}, schoolId) {
  if (!schoolId) {
    throw new Error("School ID is required.");
  }

  return {
    ...createSchoolSettings(schoolId),
    ...savedSettings,
    schoolId,
    reportSettings: {
      ...DEFAULT_SCHOOL_SETTINGS.reportSettings,
      ...savedSettings.reportSettings
    },
    preferences: {
      ...DEFAULT_SCHOOL_SETTINGS.preferences,
      ...savedSettings.preferences
    }
  };
}

/**
 * Validate the complete settings object.
 */
export function validateSchoolSettings(settings) {
  const errors = [];

  if (!settings?.schoolId) {
    errors.push("School ID is required.");
  }

  if (!ALLOWED_LEVELS.includes(settings?.academicLevel)) {
    errors.push("Invalid academic level.");
  }

  if (
    !settings?.preferences ||
    !Object.values(SCHOOL_THEMES).includes(settings.preferences.theme)
  ) {
    errors.push("Invalid theme preference.");
  }

  return {
    valid: errors.length === 0,
    errors
  };
    }
