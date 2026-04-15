CLASS zcl_mm_physical_inventory_boi DEFINITION
  PUBLIC
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_http_service_extension .

    TYPES : BEGIN OF ty_item,
              Date(10)        TYPE c,
              Plant           TYPE I_PhysicalInventoryDocumentTP-Plant,
              StorageLocation TYPE I_PhysicalInventoryDocumentTP-StorageLocation,
              Material        TYPE i_product-product,
              Batch(10)       TYPE c,
              Quantity(13)    TYPE p DECIMALS 3,
              SalesOrder      TYPE I_PhysInvtryDocumentItemTP-SalesOrder,
              SalesOrderItem  TYPE I_PhysInvtryDocumentItemTP-SalesOrderItem,
            END OF   ty_item.

    TYPES : BEGIN OF ty_Respo,
              msg(1)   TYPE c,
              Material TYPE i_product-product,
              DoNo(10) TYPE c,
              error    TYPE string,
            END OF   ty_Respo.

    CLASS-DATA : it_item  TYPE TABLE OF ty_item,
                 it_respo TYPE TABLE OF ty_respo,
                 wa_respo TYPE ty_respo,
                 wa_item  TYPE ty_item.


    TYPES : BEGIN OF ty_pay,
              tableData LIKE it_item,
            END OF ty_pay.

    CLASS-DATA : wa_pay TYPE ty_pay.
 CLASS-METHODS
      get_mat
        IMPORTING VALUE(mat)      TYPE i_product-Product
        RETURNING VALUE(material) TYPE char18.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_MM_PHYSICAL_INVENTORY_BOI IMPLEMENTATION.


  METHOD get_mat.
    DATA matnr TYPE char18.

    matnr = |{ mat ALPHA = IN }|.
    material = matnr.
  ENDMETHOD.


  METHOD if_http_service_extension~handle_request.

    DATA(body)  = request->get_text(  ).
    xco_cp_json=>data->from_string( body )->write_to( REF #(  wa_pay ) ).

    READ TABLE wa_pay-tabledata INTO DATA(HEAD) INDEX 1 .

*    LOOP AT wa_pay-tabledata INTO DATA(wa_tab) .
*    DATA MATER TYPE C LENGTH 18 .
*    MATER = |{ wa_tab-material ALPHA = IN }| .

   DATA(DOC) = HEAD-date+0(4) && HEAD-date+5(2) && HEAD-date+8(2) .
    IF HEAD-salesorder IS NOT INITIAL .

      MODIFY ENTITIES OF I_PhysicalInventoryDocumentTP
           ENTITY PhysicalInventoryDocument
             CREATE
             FROM VALUE #(
               ( %cid                                   = 'CID_DOCUMENT'
                 DocumentDate                           = DOC
                 PhysInventoryPlannedCountDate          = DOC
                 Plant                                  = HEAD-plant
                 StorageLocation                        = HEAD-storagelocation
                 InventorySpecialStockType              = 'E'
                 %control-DocumentDate                  = if_abap_behv=>mk-on
                 %control-PhysInventoryPlannedCountDate = if_abap_behv=>mk-on
                 %control-Plant                         = if_abap_behv=>mk-on
                 %control-StorageLocation               = if_abap_behv=>mk-on
                 %control-InventorySpecialStockType     = if_abap_behv=>mk-on ) )
             CREATE BY \_PhysicalInventoryDocumentItem
             FROM VALUE #(
               ( %cid_ref = 'CID_DOCUMENT'
                 %target = VALUE #(
                  FOR wa_tab IN wa_pay-tabledata INDEX INTO i
                   ( %cid                                = |CID_ITEM_{ i }_1|
                                      Material                            = get_mat( mat = conv #( wa_tab-material ) )
                                      PhysicalInventoryStockType          = '1'
                                      Batch                               = wa_tab-batch
                                      PhysicalInventoryItemIsZero         = 'X'
                                      SalesOrder                          =  wa_tab-salesorder
                                      SalesOrderItem                      =  wa_tab-salesorderitem
*                                      QuantityInUnitOfEntry               = <wa_tab>-quantity
                                      %control-Material                   = if_abap_behv=>mk-on
*                                      %control-QuantityInUnitOfEntry      = if_abap_behv=>mk-on
                                      %control-PhysicalInventoryItemIsZero      = if_abap_behv=>mk-on
                                      %control-PhysicalInventoryStockType = if_abap_behv=>mk-on
                                      %control-Batch = if_abap_behv=>mk-on
                                      %control-SalesOrder      = if_abap_behv=>mk-on
                                      %control-SalesOrderItem = if_abap_behv=>mk-on
                                       ) ) ) )
           FAILED   DATA(failed)
           MAPPED   DATA(mapped)
           REPORTED DATA(reported).

      COMMIT ENTITIES BEGIN
        RESPONSE OF I_PhysicalInventoryDocumentTP
          FAILED DATA(failed_commit)
          REPORTED DATA(reported_commit).

      IF reported_commit-physicalinventorydocument IS NOT INITIAL.

        LOOP AT reported_commit-physicalinventorydocument ASSIGNING FIELD-SYMBOL(<ls_reported_deep1>).
          IF <ls_reported_deep1>-%msg->if_t100_dyn_msg~msgty = 'E'.
            DATA(lv_result)   = <ls_reported_deep1>-%msg->if_message~get_longtext( ).
            wa_respo-error    = lv_result.
*            wa_respo-material = get_mat( mat = conv #( wa_tab-material ) ).
            wa_respo-msg      = 'E'.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

      ELSEIF reported_commit-physicalinventorydocumentitem IS NOT INITIAL.

        LOOP AT reported_commit-physicalinventorydocumentitem ASSIGNING FIELD-SYMBOL(<ls_reported_deep>).
          IF <ls_reported_deep>-%msg->if_t100_dyn_msg~msgty = 'E'.
            lv_result   = <ls_reported_deep>-%msg->if_message~get_longtext( ).
            wa_respo-error    = lv_result.
*            wa_respo-material = wa_tab-material.
            wa_respo-msg      = 'E'.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

      ELSE.

        LOOP AT mapped-physicalinventorydocument ASSIGNING FIELD-SYMBOL(<mappedDocument>).
          IF <mappedDocument>-%pid IS NOT INITIAL.
            CONVERT KEY OF I_PhysicalInventoryDocumentTP\\PhysicalInventoryDocument
               FROM <mappedDocument>-%pid TO DATA(documentKey).
            <mappedDocument>-PhysicalInventoryDocument = documentKey-PhysicalInventoryDocument.
            wa_respo-dono     = documentKey-PhysicalInventoryDocument.
*            wa_respo-material = wa_tab-material.
            wa_respo-msg      = 'C'.
            <mappedDocument>-FiscalYear = documentKey-FiscalYear.
            <mappedDocument>-%pid = ''.
            <mappedDocument>-%pid = ''.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

        LOOP AT mapped-physicalinventorydocumentitem ASSIGNING FIELD-SYMBOL(<mappedItem>).
          IF <mappedItem>-%pid IS NOT INITIAL.
            CONVERT KEY OF I_PhysicalInventoryDocumentTP\\PhysicalInventoryDocumentItem
               FROM <mappedItem>-%pid TO DATA(itemKey).
            <mappedItem>-PhysicalInventoryDocument = itemKey-PhysicalInventoryDocument.
            <mappedItem>-PhysicalInventoryDocumentItem = itemKey-PhysicalInventoryDocumentItem.
            <mappedItem>-FiscalYear = itemKey-FiscalYear.
            <mappedItem>-%pid = ''.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

      ENDIF.
      COMMIT ENTITIES END.

ELSE.

  MODIFY ENTITIES OF I_PhysicalInventoryDocumentTP
           ENTITY PhysicalInventoryDocument
             CREATE
             FROM VALUE #(
               ( %cid                                   = 'CID_DOCUMENT'
                 DocumentDate                           = DOC
                 PhysInventoryPlannedCountDate          = DOC
                 Plant                                  = HEAD-plant
                 StorageLocation                        = HEAD-storagelocation
                 %control-DocumentDate                  = if_abap_behv=>mk-on
                 %control-PhysInventoryPlannedCountDate = if_abap_behv=>mk-on
                 %control-Plant                         = if_abap_behv=>mk-on
                 %control-StorageLocation               = if_abap_behv=>mk-on ) )
             CREATE BY \_PhysicalInventoryDocumentItem
             FROM VALUE #(
               ( %cid_ref = 'CID_DOCUMENT'
                 %target = VALUE #( FOR wa_tab IN wa_pay-tabledata INDEX INTO i
                   ( %cid                                = |CID_ITEM_{ i }_1|
                                      Material                            = get_mat( mat = conv #( wa_tab-material ) )
                                      PhysicalInventoryStockType          = '1'
                                      Batch                               = wa_tab-batch
                                      PhysicalInventoryItemIsZero         = 'X'
*                                      QuantityInUnitOfEntry               = <wa_tab>-quantity
                                      %control-Material                   = if_abap_behv=>mk-on
*                                      %control-QuantityInUnitOfEntry      = if_abap_behv=>mk-on
                                     %control-PhysicalInventoryItemIsZero      = if_abap_behv=>mk-on
                                      %control-PhysicalInventoryStockType = if_abap_behv=>mk-on
                                      %control-Batch = if_abap_behv=>mk-on ) ) ) )
           FAILED   failed
           MAPPED   mapped
           REPORTED reported.

      COMMIT ENTITIES BEGIN
        RESPONSE OF I_PhysicalInventoryDocumentTP
          FAILED failed_commit
          REPORTED reported_commit.

      IF reported_commit-physicalinventorydocument IS NOT INITIAL.

        LOOP AT reported_commit-physicalinventorydocument ASSIGNING FIELD-SYMBOL(<ls_reported_deepSAL>).
          IF <ls_reported_deepSAL>-%msg->if_t100_dyn_msg~msgty = 'E'.
            lv_result   = <ls_reported_deepSAL>-%msg->if_message~get_longtext( ).
            wa_respo-error    = lv_result.
*            wa_respo-material = wa_tab-material.
            wa_respo-msg      = 'E'.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

      ELSEIF reported_commit-physicalinventorydocumentitem IS NOT INITIAL.

        LOOP AT reported_commit-physicalinventorydocumentitem ASSIGNING FIELD-SYMBOL(<ls_reported_SAL>).
          IF <ls_reported_SAL>-%msg->if_t100_dyn_msg~msgty = 'E'.
            lv_result   = <ls_reported_SAL>-%msg->if_message~get_longtext( ).
            wa_respo-error    = lv_result.
*            wa_respo-material = wa_tab-material.
            wa_respo-msg      = 'E'.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

      ELSE.

        LOOP AT mapped-physicalinventorydocument ASSIGNING FIELD-SYMBOL(<mappedDocument1>).
          IF <mappedDocument1>-%pid IS NOT INITIAL.
            CONVERT KEY OF I_PhysicalInventoryDocumentTP\\PhysicalInventoryDocument
               FROM <mappedDocument>-%pid TO DATA(documentKey1).
            <mappedDocument1>-PhysicalInventoryDocument = documentKey1-PhysicalInventoryDocument.
            wa_respo-dono     = documentKey1-PhysicalInventoryDocument.
*            wa_respo-material = wa_tab-material.
            wa_respo-msg      = 'C'.
            <mappedDocument1>-FiscalYear = documentKey1-FiscalYear.
            <mappedDocument1>-%pid = ''.
            <mappedDocument1>-%pid = ''.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

        LOOP AT mapped-physicalinventorydocumentitem ASSIGNING FIELD-SYMBOL(<mappedItem1>).
          IF <mappedItem1>-%pid IS NOT INITIAL.
            CONVERT KEY OF I_PhysicalInventoryDocumentTP\\PhysicalInventoryDocumentItem
               FROM <mappedItem1>-%pid TO DATA(itemKey1).
            <mappedItem1>-PhysicalInventoryDocument = itemKey1-PhysicalInventoryDocument.
            <mappedItem1>-PhysicalInventoryDocumentItem = itemKey1-PhysicalInventoryDocumentItem.
            <mappedItem1>-FiscalYear = itemKey1-FiscalYear.
            <mappedItem1>-%pid = ''.
          ENDIF.
          APPEND wa_respo TO it_respo.
        ENDLOOP.

      ENDIF.
      COMMIT ENTITIES END.

ENDIF.

*    ENDLOOP.

    DATA:json TYPE REF TO if_xco_cp_json_data.
    xco_cp_json=>data->from_abap( EXPORTING ia_abap = it_respo RECEIVING ro_json_data = json ).
    json->to_string( RECEIVING rv_string = DATA(review) ).

    response->set_text( review ).
  ENDMETHOD.
ENDCLASS.
