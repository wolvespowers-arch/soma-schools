
-- Soma Schools
-- Migration 002b: Academic date integrity

-- Ensure every academic term falls within its academic year.
create or replace function public.validate_academic_term_dates()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  year_start date;
  year_end date;
begin
  select start_date, end_date
  into year_start, year_end
  from public.academic_years
  where id = new.academic_year_id
    and school_id = new.school_id;

  if not found then
    raise exception 'The selected academic year does not belong to this school.';
  end if;

  if new.start_date < year_start
     or new.end_date > year_end then
    raise exception 'Academic term dates must fall within the academic year dates.';
  end if;

  return new;
end;
$$;

create trigger academic_terms_validate_dates
before insert or update of
  academic_year_id,
  school_id,
  start_date,
  end_date
on public.academic_terms
for each row
execute function public.validate_academic_term_dates();

-- Prevent changing an academic year to dates that exclude existing terms.
create or replace function public.validate_academic_year_term_dates()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
begin
  if exists (
    select 1
    from public.academic_terms t
    where t.academic_year_id = new.id
      and t.school_id = new.school_id
      and (
        t.start_date < new.start_date
        or t.end_date > new.end_date
      )
  ) then
    raise exception 'Academic year dates cannot exclude existing academic terms.';
  end if;

  return new;
end;
$$;

create trigger academic_years_validate_term_dates
before update of start_date, end_date
on public.academic_years
for each row
execute function public.validate_academic_year_term_dates();
