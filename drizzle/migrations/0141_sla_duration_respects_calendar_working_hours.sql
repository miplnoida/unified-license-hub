CREATE OR REPLACE FUNCTION public.sla_add_duration(_start timestamptz, _hours numeric, _calendar_profile_id uuid DEFAULT NULL::uuid)
 RETURNS timestamptz
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  cal public.business_calendar_profiles;
  remaining numeric := _hours;
  cursor_at timestamptz := _start;
  local_day date;
  day_start timestamptz;
  day_end timestamptz;
  available numeric;
  guard integer := 0;
BEGIN
  IF _start IS NULL OR _hours IS NULL OR _hours <= 0 THEN RETURN NULL; END IF;
  IF _calendar_profile_id IS NULL THEN RETURN _start + (_hours * interval '1 hour'); END IF;
  SELECT * INTO cal FROM public.business_calendar_profiles WHERE id = _calendar_profile_id;
  IF NOT FOUND THEN RETURN _start + (_hours * interval '1 hour'); END IF;
  IF coalesce(array_length(cal.working_days, 1), 0) = 0
     OR cal.working_start_time IS NULL OR cal.working_end_time IS NULL
     OR cal.working_start_time >= cal.working_end_time THEN
    RAISE EXCEPTION 'INVALID_BUSINESS_CALENDAR' USING ERRCODE = '22023';
  END IF;
  WHILE remaining > 0 LOOP
    guard := guard + 1;
    IF guard > 100000 THEN RAISE EXCEPTION 'SLA_DURATION_TOO_LARGE' USING ERRCODE = '22023'; END IF;
    local_day := (cursor_at AT TIME ZONE cal.timezone)::date;
    day_start := (local_day + cal.working_start_time) AT TIME ZONE cal.timezone;
    day_end := (local_day + cal.working_end_time) AT TIME ZONE cal.timezone;
    IF extract(dow FROM local_day)::integer = ANY(cal.working_days)
       AND NOT EXISTS (SELECT 1 FROM public.business_calendar_holidays h
                        WHERE h.profile_id = cal.id AND h.holiday_date = local_day)
       AND cursor_at < day_end THEN
      cursor_at := greatest(cursor_at, day_start);
      available := extract(epoch FROM (day_end - cursor_at)) / 3600;
      IF remaining <= available THEN RETURN cursor_at + (remaining * interval '1 hour'); END IF;
      remaining := remaining - available;
    END IF;
    cursor_at := ((local_day + 1) + cal.working_start_time) AT TIME ZONE cal.timezone;
  END LOOP;
  RETURN cursor_at;
END $function$;