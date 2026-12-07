
import { createClient } from
  "https://esm.sh/@supabase/supabase-js@2";

import { SUPABASE_CONFIG } from "./config.js";

const { url, key } = SUPABASE_CONFIG;

if (
  !url ||
  !key ||
  url.includes("YOUR_SUPABASE") ||
  key.includes("YOUR_SUPABASE")
) {
  console.warn(
    "Soma Schools: Add your Supabase URL and publishable key in js/config.js."
  );
}

export const supabase =
  url &&
  key &&
  !url.includes("YOUR_SUPABASE") &&
  !key.includes("YOUR_SUPABASE")
    ? createClient(url, key, {
        auth: {
          autoRefreshToken: true,
          persistSession: true,
          detectSessionInUrl: true
        }
      })
    : null;

export function isSupabaseReady() {
  return supabase !== null;
}
