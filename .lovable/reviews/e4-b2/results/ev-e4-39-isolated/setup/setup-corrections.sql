-- EV-E4-39 isolated draft: setup correction. The sector was first saved under the pre-filled regulator (ACB) by a setup slip, so the form
-- (which follows its sector) and the fee (which follows the auto-selected regulator, see D-ISO-01) were filed under ACB. Sector was corrected on screen.
UPDATE public.form_templates     SET regulator_id='22ac9416-074c-458d-a837-40e26a6c9384' WHERE id='8abf9ddd-005c-4c38-8f90-2268cae344a2' AND regulator_id='074dbd46-12dd-43da-9076-8a335d88b9cf';
UPDATE public.fee_configurations SET regulator_id='22ac9416-074c-458d-a837-40e26a6c9384' WHERE name='Co-operative Licence Application Fee' AND regulator_id='074dbd46-12dd-43da-9076-8a335d88b9cf';
