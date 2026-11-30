CREATE OR REPLACE FUNCTION public.publish_deluxe_game_of_day(p_game_ids uuid[])
RETURNS void
LANGUAGE plpgsql
SET search_path TO 'public'
AS $function$
DECLARE
  v_expires_at timestamptz := now() + interval '24 hours';
BEGIN
  IF NOT is_admin() THEN
    RAISE EXCEPTION 'Only admins can publish Game of the Day.';
  END IF;

  IF p_game_ids IS NULL
     OR cardinality(p_game_ids) <> 3
     OR (SELECT count(DISTINCT game_id) FROM unnest(p_game_ids) AS game_id) <> 3 THEN
    RAISE EXCEPTION 'Select exactly three different games.';
  END IF;

  IF (SELECT count(*) FROM public.games
      WHERE id = ANY(p_game_ids)
        AND status = 'published'
        AND nullif(trim(game_of_day_banner_url), '') IS NOT NULL
        AND game_of_day_banner_url ~* '^https?://') <> 3 THEN
    RAISE EXCEPTION 'All three games must be published and have a valid Game of the Day banner image URL.';
  END IF;

  DELETE FROM public.deluxe_game_of_day_slots
  WHERE slot IN (1, 2, 3);

  INSERT INTO public.deluxe_game_of_day_slots (slot, game_id, expires_at, updated_at)
  VALUES
    (1, p_game_ids[1], v_expires_at, now()),
    (2, p_game_ids[2], v_expires_at, now()),
    (3, p_game_ids[3], v_expires_at, now());
END;
$function$;
