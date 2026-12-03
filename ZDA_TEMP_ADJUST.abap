*&---------------------------------------------------------------------*
*& Report  ZDA_TEMP_ADJUST
*&---------------------------------------------------------------------*
*& Automated DA17 Temperature Adjustment validation
*&
*& Settlement process mapping:
*&   ZSEM-INI = D+4  -> P_TY_IA
*&   ZSEM-RA1 = M+4  -> P_TY_RA1
*&   ZSEM-RA2 = M+13 -> P_TY_RA2
*&
*& Normal processing:
*&   - Read successfully completed settlement documents from
*&     EEDMSETTLDOC (SETTLDOCSTATUS = 02)
*&   - Determine settlement dates not yet loaded to ZDA_TEMP_ADJUST
*&   - Process dates chronologically
*&   - Run DA_17_TEMPADJ twice per date:
*&       P_PR_GT  = Group Profile / Temp Adjusted
*&       P_PR_GNT = Group Profile - No Temp Adj
*&   - Capture EXTRA_TOTAL for both executions
*&   - Capture/sum all temperature-adjusted HH interval fields
*&     from the P_PR_GT execution
*&   - Read NETACT / NETAVG from ZTNETMRDL
*&   - Calculate Difference / Percentage Difference / NET Difference
*&   - Store one row per settlement process/date
*&
*& Supports:
*&   - Existing multi-day settlement periods
*&   - Future 7-day settlement
*&   - Optional process restriction
*&   - Optional settlement-unit restriction
*&   - Controlled manual rerun / overwrite
*&---------------------------------------------------------------------*

REPORT zda_temp_adjust.

*---------------------------------------------------------------------*
* Types
*---------------------------------------------------------------------*
TYPES:
  ty_total    TYPE p LENGTH 16 DECIMALS 3,
  ty_hh_value TYPE p LENGTH 16 DECIMALS 5.

TYPES:
  BEGIN OF ty_doc,
    datefrom TYPE eedmsettldoc-datefrom,
    dateto   TYPE eedmsettldoc-dateto,
  END OF ty_doc.

TYPES:
  BEGIN OF ty_todo,
    settl_date TYPE sy-datum,
  END OF ty_todo.

TYPES:
  BEGIN OF ty_intervals,
    temp_0000  TYPE ty_hh_value,
    temp_0030  TYPE ty_hh_value,
    temp_0100  TYPE ty_hh_value,
    temp_0130  TYPE ty_hh_value,
    temp_0200  TYPE ty_hh_value,
    temp_0200l TYPE ty_hh_value,
    temp_0230  TYPE ty_hh_value,
    temp_0230l TYPE ty_hh_value,
    temp_0300  TYPE ty_hh_value,
    temp_0330  TYPE ty_hh_value,
    temp_0400  TYPE ty_hh_value,
    temp_0430  TYPE ty_hh_value,
    temp_0500  TYPE ty_hh_value,
    temp_0530  TYPE ty_hh_value,
    temp_0600  TYPE ty_hh_value,
    temp_0630  TYPE ty_hh_value,
    temp_0700  TYPE ty_hh_value,
    temp_0730  TYPE ty_hh_value,
    temp_0800  TYPE ty_hh_value,
    temp_0830  TYPE ty_hh_value,
    temp_0900  TYPE ty_hh_value,
    temp_0930  TYPE ty_hh_value,
    temp_1000  TYPE ty_hh_value,
    temp_1030  TYPE ty_hh_value,
    temp_1100  TYPE ty_hh_value,
    temp_1130  TYPE ty_hh_value,
    temp_1200  TYPE ty_hh_value,
    temp_1230  TYPE ty_hh_value,
    temp_1300  TYPE ty_hh_value,
    temp_1330  TYPE ty_hh_value,
    temp_1400  TYPE ty_hh_value,
    temp_1430  TYPE ty_hh_value,
    temp_1500  TYPE ty_hh_value,
    temp_1530  TYPE ty_hh_value,
    temp_1600  TYPE ty_hh_value,
    temp_1630  TYPE ty_hh_value,
    temp_1700  TYPE ty_hh_value,
    temp_1730  TYPE ty_hh_value,
    temp_1800  TYPE ty_hh_value,
    temp_1830  TYPE ty_hh_value,
    temp_1900  TYPE ty_hh_value,
    temp_1930  TYPE ty_hh_value,
    temp_2000  TYPE ty_hh_value,
    temp_2030  TYPE ty_hh_value,
    temp_2100  TYPE ty_hh_value,
    temp_2130  TYPE ty_hh_value,
    temp_2200  TYPE ty_hh_value,
    temp_2230  TYPE ty_hh_value,
    temp_2300  TYPE ty_hh_value,
    temp_2330  TYPE ty_hh_value,
  END OF ty_intervals.

TYPES:
  BEGIN OF ty_interval_map,
    source TYPE char20,
    target TYPE char20,
  END OF ty_interval_map.

TYPES:
  ty_interval_map_tab TYPE STANDARD TABLE OF ty_interval_map
                       WITH DEFAULT KEY.

*---------------------------------------------------------------------*
* Constants
*---------------------------------------------------------------------*
CONSTANTS:
  gc_status_complete TYPE eedmsettldoc-settldocstatus
    VALUE '02',

  gc_ini TYPE eedmsettldoc-settlprocess
    VALUE 'ZSEM-INI',

  gc_ra1 TYPE eedmsettldoc-settlprocess
    VALUE 'ZSEM-RA1',

  gc_ra2 TYPE eedmsettldoc-settlprocess
    VALUE 'ZSEM-RA2'.

*---------------------------------------------------------------------*
* Selection screen
*---------------------------------------------------------------------*
DATA:
  gv_stunit TYPE e_edmsettlunit.

SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE text-001.

PARAMETERS:
  p_proc  TYPE eedmsettldoc-settlprocess.

SELECT-OPTIONS:
  s_stunit FOR gv_stunit.

PARAMETERS:
  p_rerun TYPE sy-datum.

SELECTION-SCREEN END OF BLOCK b1.

SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE text-002.

PARAMETERS:
  p_initdt TYPE sy-datum.

SELECTION-SCREEN END OF BLOCK b2.

*---------------------------------------------------------------------*
* Global data
*---------------------------------------------------------------------*
DATA:
  gt_process TYPE STANDARD TABLE OF eedmsettldoc-settlprocess,
  gv_process TYPE eedmsettldoc-settlprocess.

*---------------------------------------------------------------------*
* Selection-screen validation
*---------------------------------------------------------------------*
AT SELECTION-SCREEN.

  IF p_proc IS NOT INITIAL.

    CASE p_proc.

      WHEN gc_ini
        OR gc_ra1
        OR gc_ra2.

      WHEN OTHERS.

        MESSAGE
          'Process must be ZSEM-INI, ZSEM-RA1 or ZSEM-RA2'
          TYPE 'E'.

    ENDCASE.

  ENDIF.

*---------------------------------------------------------------------*
* Manual rerun requires a process.
*---------------------------------------------------------------------*
  IF p_rerun IS NOT INITIAL
     AND p_proc IS INITIAL.

    MESSAGE
      'Settlement process is required for a rerun'
      TYPE 'E'.

  ENDIF.

*---------------------------------------------------------------------*
* Main processing
*---------------------------------------------------------------------*
START-OF-SELECTION.

  IF p_rerun IS NOT INITIAL.

    PERFORM process_rerun.

  ELSE.

    CLEAR gt_process.

    IF p_proc IS NOT INITIAL.

      APPEND p_proc TO gt_process.

    ELSE.

      APPEND gc_ini TO gt_process.
      APPEND gc_ra1 TO gt_process.
      APPEND gc_ra2 TO gt_process.

    ENDIF.

    LOOP AT gt_process INTO gv_process.

      PERFORM process_outstanding USING gv_process.

    ENDLOOP.

  ENDIF.

*---------------------------------------------------------------------*
* PROCESS_OUTSTANDING
*---------------------------------------------------------------------*
FORM process_outstanding
  USING iv_process TYPE eedmsettldoc-settlprocess.

  DATA:
    lv_last_entry TYPE sy-datum,
    lv_scan_from  TYPE sy-datum,
    lt_docs       TYPE STANDARD TABLE OF ty_doc,
    ls_doc        TYPE ty_doc,
    lt_todo       TYPE SORTED TABLE OF ty_todo
                    WITH UNIQUE KEY settl_date,
    ls_todo       TYPE ty_todo,
    lv_date       TYPE sy-datum,
    lv_message    TYPE string.

  CLEAR:
    lv_last_entry,
    lv_scan_from,
    lt_docs,
    lt_todo.

*---------------------------------------------------------------------*
* Find most recent date successfully written for this process.
*---------------------------------------------------------------------*
  SELECT MAX( settl_date )
    FROM zda_temp_adjust
    INTO lv_last_entry
   WHERE settlprocess = iv_process.

*---------------------------------------------------------------------*
* First execution for this process.
*---------------------------------------------------------------------*
  IF lv_last_entry IS INITIAL.

    IF p_initdt IS INITIAL.

      CONCATENATE
        'No DA17 history exists for'
        iv_process
        '- enter P_INITDT for initial load'
        INTO lv_message
        SEPARATED BY space.

      MESSAGE lv_message TYPE 'E'.

    ENDIF.

    lv_scan_from = p_initdt.

  ELSE.

    lv_scan_from = lv_last_entry + 1.

  ENDIF.

*---------------------------------------------------------------------*
* Find completed settlement documents.
*---------------------------------------------------------------------*
  SELECT datefrom
         dateto
    FROM eedmsettldoc
    INTO TABLE lt_docs
   WHERE settlprocess   = iv_process
     AND settldocstatus = gc_status_complete
     AND loevm          = space
     AND dateto         >= lv_scan_from
     AND dateto         <= sy-datum.

  IF sy-subrc <> 0.

    CONCATENATE
      'No outstanding completed settlement dates for'
      iv_process
      INTO lv_message
      SEPARATED BY space.

    MESSAGE lv_message TYPE 'S'.

    RETURN.

  ENDIF.

  SORT lt_docs BY datefrom dateto.

*---------------------------------------------------------------------*
* Expand each settlement document into individual settlement dates.
*---------------------------------------------------------------------*
  LOOP AT lt_docs INTO ls_doc.

    IF ls_doc-datefrom < lv_scan_from.
      lv_date = lv_scan_from.
    ELSE.
      lv_date = ls_doc-datefrom.
    ENDIF.

    WHILE lv_date <= ls_doc-dateto
      AND lv_date <= sy-datum.

      CLEAR ls_todo.
      ls_todo-settl_date = lv_date.

      INSERT ls_todo INTO TABLE lt_todo.

      lv_date = lv_date + 1.

    ENDWHILE.

  ENDLOOP.

  IF lt_todo IS INITIAL.

    CONCATENATE
      'No new DA17 dates to process for'
      iv_process
      INTO lv_message
      SEPARATED BY space.

    MESSAGE lv_message TYPE 'S'.

    RETURN.

  ENDIF.

*---------------------------------------------------------------------*
* Process outstanding dates chronologically.
*---------------------------------------------------------------------*
  LOOP AT lt_todo INTO ls_todo.

    PERFORM process_date
      USING
        iv_process
        ls_todo-settl_date.

  ENDLOOP.

ENDFORM.

*---------------------------------------------------------------------*
* PROCESS_RERUN
*---------------------------------------------------------------------*
FORM process_rerun.

  DATA:
    lv_settldoc TYPE eedmsettldoc-settldoc.

*---------------------------------------------------------------------*
* A rerun is only permitted where settlement actually completed.
*---------------------------------------------------------------------*
  CLEAR lv_settldoc.

  SELECT SINGLE settldoc
    FROM eedmsettldoc
    INTO lv_settldoc
   WHERE settlprocess   = p_proc
     AND settldocstatus = gc_status_complete
     AND loevm          = space
     AND datefrom       <= p_rerun
     AND dateto         >= p_rerun.

  IF sy-subrc <> 0.

    MESSAGE
      'No completed settlement document exists for process/date'
      TYPE 'E'.

  ENDIF.

  PERFORM process_date
    USING
      p_proc
      p_rerun.

ENDFORM.

*---------------------------------------------------------------------*
* PROCESS_DATE
*---------------------------------------------------------------------*
FORM process_date
  USING
    iv_process TYPE eedmsettldoc-settlprocess
    iv_date    TYPE sy-datum.

  DATA:
    lv_temp_adj     TYPE ty_total,
    lv_non_temp_adj TYPE ty_total,
    lv_temp_diff    TYPE ty_total,
    lv_pct_diff     TYPE p LENGTH 8 DECIMALS 4,
    lv_netact       TYPE ztnetmrdl-netact,
    lv_netavg       TYPE ztnetmrdl-netavg,
    lv_net_diff     TYPE p LENGTH 8 DECIMALS 2,
    ls_intervals    TYPE ty_intervals.

*---------------------------------------------------------------------*
* Temperature Adjusted / Group Profile.
*---------------------------------------------------------------------*
  CLEAR:
    lv_temp_adj,
    ls_intervals.

  PERFORM get_query_total
    USING
      iv_process
      iv_date
      'GT'
    CHANGING
      lv_temp_adj
      ls_intervals.

*---------------------------------------------------------------------*
* Non-Temperature Adjusted / Group Profile - No Temp Adj.
*---------------------------------------------------------------------*
  CLEAR lv_non_temp_adj.

  PERFORM get_query_total
    USING
      iv_process
      iv_date
      'GNT'
    CHANGING
      lv_non_temp_adj
      ls_intervals.

*---------------------------------------------------------------------*
* NET Actual / Three Year Average.
*---------------------------------------------------------------------*
  CLEAR:
    lv_netact,
    lv_netavg.

  PERFORM get_net_temperature
    USING
      iv_date
    CHANGING
      lv_netact
      lv_netavg.

*---------------------------------------------------------------------*
* Calculate master-sheet values.
*---------------------------------------------------------------------*
  CLEAR:
    lv_temp_diff,
    lv_pct_diff,
    lv_net_diff.

  "Difference = Non Temp Adjusted - Temperature Adjusted
  lv_temp_diff = lv_non_temp_adj - lv_temp_adj.

  "Percentage Difference = Difference / Non Temp Adjusted * 100
  IF lv_non_temp_adj <> 0.

    lv_pct_diff =
      ( lv_temp_diff / lv_non_temp_adj ) * 100.

  ENDIF.

  "NET Difference = NET Actual - Three Year Average NET
  lv_net_diff = lv_netact - lv_netavg.

*---------------------------------------------------------------------*
* Save final result.
*---------------------------------------------------------------------*
  PERFORM save_result
    USING
      iv_process
      iv_date
      lv_temp_adj
      lv_non_temp_adj
      lv_temp_diff
      lv_pct_diff
      lv_netact
      lv_netavg
      lv_net_diff
      ls_intervals.

*---------------------------------------------------------------------*
* Concise background job log.
*---------------------------------------------------------------------*
  PERFORM log_success
    USING
      iv_process
      iv_date.

ENDFORM.

*---------------------------------------------------------------------*
* GET_QUERY_TOTAL
*
* IV_PROFILE:
*   GT  = Group Profile / Temperature Adjusted
*   GNT = Group Profile - No Temp Adj
*---------------------------------------------------------------------*
FORM get_query_total
  USING
    iv_process TYPE eedmsettldoc-settlprocess
    iv_date    TYPE sy-datum
    iv_profile TYPE char3
  CHANGING
    cv_total     TYPE ty_total
    cs_intervals TYPE ty_intervals.

  DATA:
    lr_data         TYPE REF TO data,
    lt_rsparams     TYPE TABLE OF rsparams,
    ls_rsparams     TYPE rsparams,
    ls_stunit       LIKE LINE OF s_stunit,
    lv_total        TYPE ty_total,
    lv_found        TYPE abap_bool,
    lt_interval_map TYPE ty_interval_map_tab,
    ls_interval_map TYPE ty_interval_map.

  FIELD-SYMBOLS:
    <lt_data>      TYPE ANY TABLE,
    <ls_data>      TYPE any,
    <total>        TYPE any,
    <interval_src> TYPE any,
    <interval_tgt> TYPE any.

  CLEAR:
    cv_total,
    lv_total,
    lv_found,
    lt_rsparams,
    lr_data.

*---------------------------------------------------------------------*
* Settlement Date.
*---------------------------------------------------------------------*
  PERFORM add_parameter
    TABLES lt_rsparams
    USING
      'P_DATEFR'
      iv_date.

*---------------------------------------------------------------------*
* Settlement run radio buttons.
*---------------------------------------------------------------------*
  PERFORM add_parameter
    TABLES lt_rsparams
    USING 'P_TY_IA' space.

  PERFORM add_parameter
    TABLES lt_rsparams
    USING 'P_TY_RA1' space.

  PERFORM add_parameter
    TABLES lt_rsparams
    USING 'P_TY_RA2' space.

*---------------------------------------------------------------------*
* Process -> DA_17_TEMPADJ settlement-run mapping.
*---------------------------------------------------------------------*
  CASE iv_process.

    WHEN gc_ini.

      PERFORM set_parameter
        TABLES lt_rsparams
        USING 'P_TY_IA' 'X'.

    WHEN gc_ra1.

      PERFORM set_parameter
        TABLES lt_rsparams
        USING 'P_TY_RA1' 'X'.

    WHEN gc_ra2.

      PERFORM set_parameter
        TABLES lt_rsparams
        USING 'P_TY_RA2' 'X'.

    WHEN OTHERS.

      MESSAGE
        'Invalid settlement process passed to DA17 query'
        TYPE 'E'.

  ENDCASE.

*---------------------------------------------------------------------*
* Profile radio buttons.
*---------------------------------------------------------------------*
  PERFORM add_parameter
    TABLES lt_rsparams
    USING 'P_PR_GNT' space.

  PERFORM add_parameter
    TABLES lt_rsparams
    USING 'P_PR_GT' space.

*---------------------------------------------------------------------*
* Select requested DA17 profile type.
*---------------------------------------------------------------------*
  CASE iv_profile.

    WHEN 'GT'.

      PERFORM set_parameter
        TABLES lt_rsparams
        USING 'P_PR_GT' 'X'.

    WHEN 'GNT'.

      PERFORM set_parameter
        TABLES lt_rsparams
        USING 'P_PR_GNT' 'X'.

    WHEN OTHERS.

      MESSAGE
        'Invalid profile selection passed to DA17 query'
        TYPE 'E'.

  ENDCASE.

*---------------------------------------------------------------------*
* Optional Settlement Unit selection.
*---------------------------------------------------------------------*
  LOOP AT s_stunit INTO ls_stunit.

    CLEAR ls_rsparams.

    ls_rsparams-selname = 'S_STUNIT'.
    ls_rsparams-kind    = 'S'.
    ls_rsparams-sign    = ls_stunit-sign.
    ls_rsparams-option  = ls_stunit-option.
    ls_rsparams-low     = ls_stunit-low.
    ls_rsparams-high    = ls_stunit-high.

    APPEND ls_rsparams TO lt_rsparams.

  ENDLOOP.

*---------------------------------------------------------------------*
* Build interval map only for Temperature Adjusted execution.
*---------------------------------------------------------------------*
  IF iv_profile = 'GT'.

    CLEAR cs_intervals.

    PERFORM build_interval_map
      CHANGING lt_interval_map.

  ENDIF.

*---------------------------------------------------------------------*
* Capture SQ01 ALV data without displaying it.
*---------------------------------------------------------------------*
  TRY.

      cl_salv_bs_runtime_info=>set(
        EXPORTING
          display  = abap_false
          metadata = abap_false
          data     = abap_true ).

*---------------------------------------------------------------------*
* Existing SQ01 query.
*---------------------------------------------------------------------*
      SUBMIT aqfkast_datagg==da_17_tempadj=
        WITH SELECTION-TABLE lt_rsparams
        AND RETURN.

*---------------------------------------------------------------------*
* Capture returned query data.
*---------------------------------------------------------------------*
      cl_salv_bs_runtime_info=>get_data_ref(
        IMPORTING
          r_data = lr_data ).

      IF lr_data IS INITIAL.

        cl_salv_bs_runtime_info=>clear( ).

        MESSAGE
          'DA_17_TEMPADJ returned no data'
          TYPE 'E'.

      ENDIF.

      ASSIGN lr_data->* TO <lt_data>.

      IF <lt_data> IS NOT ASSIGNED.

        cl_salv_bs_runtime_info=>clear( ).

        MESSAGE
          'Unable to access DA_17_TEMPADJ output'
          TYPE 'E'.

      ENDIF.

*---------------------------------------------------------------------*
* Aggregate EXTRA_TOTAL and, for GT, all half-hour interval fields.
*---------------------------------------------------------------------*
      LOOP AT <lt_data> ASSIGNING <ls_data>.

        UNASSIGN <total>.

        ASSIGN COMPONENT 'EXTRA_TOTAL'
          OF STRUCTURE <ls_data>
          TO <total>.

        IF <total> IS ASSIGNED.

          lv_found = abap_true.
          lv_total = lv_total + <total>.

        ENDIF.

*---------------------------------------------------------------------*
* Temperature-adjusted HH intervals only.
*---------------------------------------------------------------------*
        IF iv_profile = 'GT'.

          LOOP AT lt_interval_map INTO ls_interval_map.

            UNASSIGN:
              <interval_src>,
              <interval_tgt>.

            ASSIGN COMPONENT ls_interval_map-source
              OF STRUCTURE <ls_data>
              TO <interval_src>.

            ASSIGN COMPONENT ls_interval_map-target
              OF STRUCTURE cs_intervals
              TO <interval_tgt>.

            IF <interval_src> IS ASSIGNED
               AND <interval_tgt> IS ASSIGNED.

              <interval_tgt> =
                <interval_tgt> + <interval_src>.

            ELSE.

              cl_salv_bs_runtime_info=>clear( ).

              MESSAGE
                'Expected DA17 half-hour field not found'
                TYPE 'E'.

            ENDIF.

          ENDLOOP.

        ENDIF.

      ENDLOOP.

      cl_salv_bs_runtime_info=>clear( ).

      IF lv_found = abap_false.

        MESSAGE
          'EXTRA_TOTAL not found in DA_17_TEMPADJ output'
          TYPE 'E'.

      ENDIF.

    CATCH cx_salv_bs_sc_runtime_info.

      cl_salv_bs_runtime_info=>clear( ).

      MESSAGE
        'Failed to retrieve DA_17_TEMPADJ output'
        TYPE 'E'.

  ENDTRY.

  cv_total = lv_total.

ENDFORM.

*---------------------------------------------------------------------*
* BUILD_INTERVAL_MAP
*---------------------------------------------------------------------*
FORM build_interval_map
  CHANGING ct_map TYPE ty_interval_map_tab.

  DATA:
    ls_map   TYPE ty_interval_map,
    lv_index TYPE i,
    lv_hour  TYPE i,
    lv_hh    TYPE n LENGTH 2,
    lv_mm    TYPE n LENGTH 2.

  CLEAR ct_map.

*---------------------------------------------------------------------*
* 48 normal half-hour intervals.
*---------------------------------------------------------------------*
  DO 48 TIMES.

    lv_index = sy-index - 1.
    lv_hour  = lv_index DIV 2.
    lv_hh    = lv_hour.

    IF lv_index MOD 2 = 0.
      lv_mm = '00'.
    ELSE.
      lv_mm = '30'.
    ENDIF.

    CLEAR ls_map.

    CONCATENATE 'EXTRA_'
                lv_hh
                lv_mm
           INTO ls_map-source.

    CONCATENATE 'TEMP_'
                lv_hh
                lv_mm
           INTO ls_map-target.

    APPEND ls_map TO ct_map.

  ENDDO.

*---------------------------------------------------------------------*
* Long-day / clock-change intervals.
*---------------------------------------------------------------------*
  CLEAR ls_map.
  ls_map-source = 'EXTRA_0200L'.
  ls_map-target = 'TEMP_0200L'.
  APPEND ls_map TO ct_map.

  CLEAR ls_map.
  ls_map-source = 'EXTRA_0230L'.
  ls_map-target = 'TEMP_0230L'.
  APPEND ls_map TO ct_map.

ENDFORM.

*---------------------------------------------------------------------*
* ADD_PARAMETER
*---------------------------------------------------------------------*
FORM add_parameter
  TABLES
    ct_rsparams STRUCTURE rsparams
  USING
    iv_name  TYPE rsparams-selname
    iv_value TYPE any.

  DATA:
    ls_rsparams TYPE rsparams.

  CLEAR ls_rsparams.

  ls_rsparams-selname = iv_name.
  ls_rsparams-kind    = 'P'.
  ls_rsparams-sign    = 'I'.
  ls_rsparams-option  = 'EQ'.
  ls_rsparams-low     = iv_value.

  APPEND ls_rsparams TO ct_rsparams.

ENDFORM.

*---------------------------------------------------------------------*
* SET_PARAMETER
*---------------------------------------------------------------------*
FORM set_parameter
  TABLES
    ct_rsparams STRUCTURE rsparams
  USING
    iv_name  TYPE rsparams-selname
    iv_value TYPE any.

  FIELD-SYMBOLS:
    <ls_rsparams> TYPE rsparams.

  READ TABLE ct_rsparams
    ASSIGNING <ls_rsparams>
    WITH KEY selname = iv_name.

  IF sy-subrc = 0.

    <ls_rsparams>-low = iv_value.

  ELSE.

    PERFORM add_parameter
      TABLES ct_rsparams
      USING
        iv_name
        iv_value.

  ENDIF.

ENDFORM.

*---------------------------------------------------------------------*
* GET_NET_TEMPERATURE
*---------------------------------------------------------------------*
FORM get_net_temperature
  USING
    iv_date TYPE sy-datum
  CHANGING
    cv_netact TYPE ztnetmrdl-netact
    cv_netavg TYPE ztnetmrdl-netavg.

  CLEAR:
    cv_netact,
    cv_netavg.

  SELECT SINGLE
         netact
         netavg
    FROM ztnetmrdl
    INTO (cv_netact,
          cv_netavg)
   WHERE date1 = iv_date.

  IF sy-subrc <> 0.

    MESSAGE
      'No ZTNETMRDL temperature record exists for settlement date'
      TYPE 'E'.

  ENDIF.

ENDFORM.

*---------------------------------------------------------------------*
* SAVE_RESULT
*---------------------------------------------------------------------*
FORM save_result
  USING
    iv_process      TYPE eedmsettldoc-settlprocess
    iv_date         TYPE sy-datum
    iv_temp_adj     TYPE ty_total
    iv_non_temp_adj TYPE ty_total
    iv_temp_diff    TYPE ty_total
    iv_pct_diff     TYPE p
    iv_netact       TYPE ztnetmrdl-netact
    iv_netavg       TYPE ztnetmrdl-netavg
    iv_net_diff     TYPE p
    is_intervals    TYPE ty_intervals.

  DATA:
    ls_result TYPE zda_temp_adjust.

  CLEAR ls_result.

  ls_result-settlprocess = iv_process.
  ls_result-settl_date   = iv_date.

  ls_result-temp_adj     = iv_temp_adj.
  ls_result-non_temp_adj = iv_non_temp_adj.
  ls_result-temp_diff    = iv_temp_diff.
  ls_result-pct_diff     = iv_pct_diff.

  ls_result-net_act      = iv_netact.
  ls_result-net_avg      = iv_netavg.
  ls_result-net_diff     = iv_net_diff.

*---------------------------------------------------------------------*
* Add all temperature-adjusted half-hour intervals.
*---------------------------------------------------------------------*
  MOVE-CORRESPONDING is_intervals TO ls_result.

  GET TIME STAMP FIELD ls_result-created_on.

*---------------------------------------------------------------------*
* Explicit rerun overwrites/creates the requested process/date.
* Normal automated processing remains insert-only.
*---------------------------------------------------------------------*
  IF p_rerun IS NOT INITIAL.

    MODIFY zda_temp_adjust
      FROM ls_result.

    IF sy-subrc <> 0.

      MESSAGE
        'Failed to update DA17 rerun result'
        TYPE 'E'.

    ENDIF.

  ELSE.

    INSERT zda_temp_adjust
      FROM ls_result.

    IF sy-subrc <> 0.

      MESSAGE
        'Failed to insert DA17 result'
        TYPE 'E'.

    ENDIF.

  ENDIF.

  COMMIT WORK AND WAIT.

ENDFORM.

*---------------------------------------------------------------------*
* LOG_SUCCESS
*---------------------------------------------------------------------*
FORM log_success
  USING
    iv_process TYPE eedmsettldoc-settlprocess
    iv_date    TYPE sy-datum.

  DATA:
    lv_message TYPE string.

  CONCATENATE
    'DA17 completed successfully:'
    iv_process
    iv_date
    INTO lv_message
    SEPARATED BY space.

  MESSAGE lv_message TYPE 'S'.

ENDFORM.
