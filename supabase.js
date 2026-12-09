
/* =========================================
   SOMA SCHOOLS
   SUPABASE DATABASE CONNECTION
   File: js/supabase.js
========================================= */

import { createClient } from
  "https://esm.sh/@supabase/supabase-js@2";

import { SUPABASE_CONFIG } from "./config.js";


/* =========================================
   CONFIGURATION VALIDATION
========================================= */

const supabaseUrl = SUPABASE_CONFIG.url;
const supabaseKey =
  SUPABASE_CONFIG.anonKey ||
  SUPABASE_CONFIG.publishableKey;


const isPlaceholder =
  !supabaseKey ||
  supabaseKey === "YOUR_SUPABASE_PUBLISHABLE_KEY" ||
  supabaseKey === "YOUR_SUPABASE_ANON_KEY";

export const isSupabaseReady =
  Boolean(supabaseUrl && supabaseKey && !isPlaceholder);


/* =========================================
   DATABASE CLIENT
========================================= */

let client = null;

if (isSupabaseReady) {
  client = createClient(
    supabaseUrl,
    supabaseKey,
    {
      auth: {
        autoRefreshToken: true,
        persistSession: true,
        detectSessionInUrl: true,
        flowType: "pkce"
      },

      global: {
        headers: {
          "X-Client-Info": "soma-schools-web"
        }
      }
    }
  );
}


/* =========================================
   EXPORTED CLIENT
========================================= */

export const supabase = client;


/* =========================================
   CONNECTION STATUS
========================================= */

export function getSupabaseStatus() {
  return {
    ready: isSupabaseReady,
    connected: Boolean(supabase),
    projectUrl: isSupabaseReady
      ? supabaseUrl
      : null
  };
}


/* =========================================
   CONNECTION CHECK
========================================= */

export async function checkSupabaseConnection() {
  if (!isSupabaseReady || !supabase) {
    return {
      success: false,
      message: "Supabase configuration is missing."
    };
  }

  try {
    const { error } = await supabase
      .from("schools")
      .select("id")
      .limit(1);

    if (error) {
      return {
        success: false,
        message: error.message
      };
    }

    return {
      success: true,
      message: "Soma Schools database is reachable."
    };

  } catch (error) {
    return {
      success: false,
      message: error.message ||
        "Unable to reach the database."
    };
  }
}
