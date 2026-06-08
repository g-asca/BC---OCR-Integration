namespace KeyFor.KF13.Inbound;

using Microsoft.Warehouse.Document;
using Microsoft.Inventory.Item;
using Microsoft.Warehouse.Activity;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Purchases.Document;

page 52008 "Whse. Source Lines Buffer"
{
    PageType = Worksheet;
    CaptionML = ENU = 'Get Source Document Lines', ITA = 'Prendi righe documenti origine';
    SourceTable = "Whse. Source Line Buffer";
    SourceTableTemporary = true;
    InsertAllowed = false;
    DeleteAllowed = false;
    LinksAllowed = false;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            group(General)
            {
                CaptionML = ENU = 'General', ITA = 'Generale';

                field(DestinationTypeFilter; DestinationTypeFilter)
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Destination Type', ITA = 'Tipo destinazione';
                    Editable = false;
                    trigger OnValidate()
                    begin
                        DestinationNoFilter := '';
                        RebuildBuffer();
                    end;
                }

                field(DestinationNoFilter; DestinationNoFilter)
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Destination No.', ITA = 'Nr. destinazione';
                    ToolTipML = ENU = 'Specifies the destination number used as source document filter.',
                                ITA = 'Specifica il numero destinazione usato come filtro.';
                    trigger OnValidate()
                    begin
                        RebuildBuffer();
                    end;

                    trigger OnLookup(var Text: Text): Boolean
                    var
                        VendorRec: Record Vendor;
                        CustomerRec: Record Customer;
                        LocationRec: Record Location;
                    begin
                        case DestinationTypeFilter of
                            DestinationTypeFilter::Vendor:
                                begin
                                    if Page.RunModal(0, VendorRec) = Action::LookupOK then begin
                                        DestinationNoFilter := VendorRec."No.";
                                        RebuildBuffer();
                                    end;
                                end;
                            DestinationTypeFilter::Customer:
                                begin
                                    if Page.RunModal(0, CustomerRec) = Action::LookupOK then begin
                                        DestinationNoFilter := CustomerRec."No.";
                                        RebuildBuffer();
                                    end;
                                end;
                            DestinationTypeFilter::Location:
                                begin
                                    if Page.RunModal(0, LocationRec) = Action::LookupOK then begin
                                        DestinationNoFilter := LocationRec.Code;
                                        RebuildBuffer();
                                    end;
                                end;
                        end;
                        Text := DestinationNoFilter;
                        exit(true);
                    end;
                }

                field(ShowLinesFilter; ShowLinesFilter)
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Show Lines', ITA = 'Mostra righe';
                    ToolTipML = ENU = 'Toggle to show or hide lines in the list.',
                                ITA = 'Abilita per mostrare le righe nella lista.';
                    trigger OnValidate()
                    begin
                        CurrPage.Update(false);
                    end;
                }

                group(ItemHandling)
                {
                    CaptionML = ENU = 'Item Handling', ITA = 'Gestione articoli';

                    field(ItemNo; ItemNo)
                    {
                        ApplicationArea = all;
                        CaptionML = ENU = 'Item No.', ITA = 'Nr. Articolo';
                        TableRelation = Item."No.";
                        trigger OnValidate()
                        begin
                            ApplyItemFilter();
                        end;
                    }

                    field(QtyToHandle; QtyToHandle)
                    {
                        ApplicationArea = all;
                        CaptionML = ENU = 'Quantity to Handle', ITA = 'Quantità da gestire';
                        BlankZero = true;
                        DecimalPlaces = 0 : 5;
                        trigger OnValidate()
                        var
                            ErrTxt001: TextConst ENU = 'Please enter an Item Number first !', ITA = 'Inserire prima un numero di articolo !';
                            ErrTxt002: TextConst ENU = 'Quantity must be postive !', ITA = 'La quantità deve essere positiva !';
                            Notify: Notification;
                        begin
                            if ItemNo = '' then
                                Notify.Message(ErrTxt001);
                            if QtyToHandle < 0 then
                                Notify.Message(ErrTxt002);
                            if Rec.FindSet(true) then
                                Rec.ModifyAll("Qty. to Receive", 0, true);
                            SetQtyToHandle();
                        end;
                    }

                    field(QtyHandled; QtyHandled)
                    {
                        ApplicationArea = all;
                        CaptionML = ENU = 'Quantity Handled', ITA = 'Quantità gestita';
                        BlankZero = true;
                        DecimalPlaces = 0 : 5;
                        Editable = false;
                        Enabled = false;
                    }
                }
            }

            repeater(Lines)
            {
                Visible = ShowLinesFilter;

                field(Selected; Rec.Selected)
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Selected', ITA = 'Selezionato';
                    StyleExpr = LineStyle;
                    trigger OnValidate()
                    begin
                        if Rec."Is Header Line" then begin
                            SetDocumentSelected(Rec."Source Document", Rec."Source No.", Rec.Selected);
                            CurrPage.Update(false);
                        end;
                    end;
                }

                field("Source Document"; Rec."Source Document")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Source Document', ITA = 'Documento origine';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Source No."; Rec."Source No.")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Source No.', ITA = 'Nr. origine';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Due Date"; Rec."Due Date")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Due Date', ITA = 'Data scadenza';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Item No."; Rec."Item No.")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Item No.', ITA = 'Nr. articolo';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Variant Code"; Rec."Variant Code")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Variant Code', ITA = 'Cod. variante';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("External Document No."; Rec."External Document No.")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'External Document No.', ITA = 'Nr. riferimento';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Destination Type"; Rec."Destination Type")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Destination Type', ITA = 'Tipo destinazione';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Destination No."; Rec."Destination No.")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Destination No.', ITA = 'Nr. destinazione';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Description', ITA = 'Descrizione';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field(Quantity; Rec.Quantity)
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Quantity', ITA = 'Quantità';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Qty. Outstanding"; Rec."Qty. Outstanding")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Qty. Outstanding', ITA = 'Qtà inevasa';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Qty. to Receive"; Rec."Qty. to Receive")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Qty. to Receive', ITA = 'Qtà da ricevere';
                    Editable = not Rec."Is Header Line";
                    StyleExpr = LineStyle;
                }

                field("Unit of Measure Code"; Rec."Unit of Measure Code")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Unit of Measure Code', ITA = 'Cod. unità di misura';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Posting Date"; Rec."Posting Date")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Posting Date', ITA = 'Data di registrazione';
                    Editable = false;
                    StyleExpr = LineStyle;
                }

                field("Document Date"; Rec."Document Date")
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Document Date', ITA = 'Data documento';
                    Editable = false;
                    StyleExpr = LineStyle;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ConfirmSelection)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Accept', ITA = 'Accetta';
                Image = Approve;
                ToolTipML = ENU = 'Insert selected lines into the warehouse receipt.',
                            ITA = 'Inserisce le righe selezionate nel carico warehouse.';
                trigger OnAction()
                begin
                    if not HasSelectedLines() then begin
                        Message(NoLinesSelectedErr);
                        exit;
                    end;
                    ReceiptHeader.Find();
                    InboundMgt.CreateReceiptLines(Rec, ReceiptHeader);
                    CreateOCRReceiptLines();
                    CurrPage.Close();
                end;
            }

            action(LoadOCR)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Load OCR', ITA = 'Carica OCR';
                Image = Import;
                ToolTipML = ENU = 'Upload a DDT document and extract lines via OCR.',
                            ITA = 'Carica un documento DDT ed estrae le righe via OCR.';
                trigger OnAction()
                begin
                    LoadFromOCR();
                end;
            }

            action(SelectAll)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Select All', ITA = 'Seleziona tutto';
                Image = SelectEntries;
                ToolTipML = ENU = 'Mark all visible lines as selected.', ITA = 'Segna tutte le righe visibili come selezionate.';
                trigger OnAction()
                begin
                    SetAllSelected(true);
                end;
            }

            action(DeselectAll)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Deselect All', ITA = 'Deseleziona tutto';
                Image = Cancel;
                ToolTipML = ENU = 'Clear all selections.', ITA = 'Rimuove tutte le selezioni.';
                trigger OnAction()
                begin
                    SetAllSelected(false);
                end;
            }

            action(UseItemFromLine)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Use Item from Line', ITA = 'Usa articolo dalla riga';
                Image = FilterLines;
                Enabled = not Rec."Is Header Line";
                ToolTipML = ENU = 'Sets the Item No. filter from the currently selected line.',
                            ITA = 'Imposta il filtro Nr. Articolo dalla riga corrente.';
                trigger OnAction()
                begin
                    ItemNo := Rec."Item No.";
                    ApplyItemFilter();
                end;
            }
        }

        area(Promoted)
        {
            actionref(ConfirmSelection_Promoted; ConfirmSelection) { }
            actionref(LoadOCR_Promoted; LoadOCR) { }
            actionref(SelectAll_Promoted; SelectAll) { }
            actionref(DeselectAll_Promoted; DeselectAll) { }
            actionref(UseItemFromLine_Promoted; UseItemFromLine) { }
        }
    }

    var
        ReceiptHeader: Record "Warehouse Receipt Header";
        InboundMgt: Codeunit "Whse. Inbound Management";
        DestinationTypeFilter: Enum "Destination Type";
        LineStyle: Text;
        DestinationNoFilter: Code[20];
        ItemNo: Code[20];
        QtyToHandle: Decimal;
        QtyHandled: Decimal;
        ShowLinesFilter: Boolean;
        VendorNo: Code[20];
        DDTDocDate: Date;
        DDTDocNo: Code[20];
        DDTExtDocNo: Code[35];
        NoLinesSelectedErr: TextConst ENU = '', ITA = 'Seleziona almeno una riga prima di confermare.';
        QtyCalculated: Boolean;

    trigger OnOpenPage()
    begin
        ShowLinesFilter := true;
        QtyCalculated := false;
    end;

    trigger OnAfterGetRecord()
    begin
        if Rec."Is Header Line" then begin
            LineStyle := 'Strong';
            ItemNo := '';
        end else begin
            LineStyle := 'Standard';
            ItemNo := Rec."Item No.";
        end;

        if not QtyCalculated then begin
            CalcQtyHandled();
            QtyCalculated := true;
        end;
    end;


    procedure SetReceiptHeader(WhseReceiptHeader: Record "Warehouse Receipt Header")
    begin
        ReceiptHeader := WhseReceiptHeader;
        DestinationTypeFilter := DestinationTypeFilter::Vendor;
        DestinationNoFilter := ReceiptHeader."Destination No.";
        VendorNo := ReceiptHeader."Destination No.";
        DDTDocNo := '';
        DDTExtDocNo := '';
        DDTDocDate := 0D;
    end;

    local procedure ApplyItemFilter()
    var
        TempLine: Record "Whse. Source Line Buffer";
    begin
        // Only apply SetRange if user explicitly typed an item
        if ItemNo <> '' then
            Rec.SetRange("Item No.", ItemNo)
        else
            Rec.SetRange("Item No.");

        // Totals always from ALL lines regardless of filter
        TempLine.Copy(Rec, true);
        TempLine.Reset();
        TempLine.SetRange("Is Header Line", false);
        TempLine.CalcSums("Qty. to Receive", Quantity);
        QtyToHandle := TempLine."Qty. to Receive";
        QtyHandled := TempLine.Quantity;

        CurrPage.Update(false);
    end;

    local procedure SetQtyToHandle()
    begin
        if Rec.FindSet(true) then begin
            QtyHandled := 0;
            repeat
                if QtyToHandle < Rec."Qty. Outstanding" then begin
                    Rec."Qty. to Receive" := QtyToHandle;
                    QtyHandled += QtyToHandle;
                    QtyToHandle := 0;
                end else begin
                    Rec."Qty. to Receive" := Rec."Qty. Outstanding";
                    QtyHandled += Rec."Qty. Outstanding";
                    QtyToHandle := QtyToHandle - Rec."Qty. Outstanding";
                end;
                Rec.Selected := true;
                Rec.Modify(true);
            until (QtyToHandle = 0) or (Rec.Next() = 0);
        end;
    end;

    local procedure CalcQtyHandled()
    var
        TempLine: Record "Whse. Source Line Buffer";
    begin
        TempLine.Copy(Rec, true);
        TempLine.Reset();
        TempLine.SetRange("Is Header Line", false);
        QtyHandled := 0;
        QtyToHandle := 0;
        if TempLine.FindSet(false) then
            repeat
                QtyHandled += TempLine.Quantity;
                QtyToHandle += TempLine."Qty. to Receive";
            until TempLine.Next() = 0;
    end;

    local procedure RebuildBuffer()
    var
        BufferLine: Record "Whse. Source Line Buffer";
    begin
        Rec.Reset();
        Rec.DeleteAll();
        InboundMgt.BuildBuffer(Rec, DestinationTypeFilter, DestinationNoFilter, ReceiptHeader."No.");

        // Remove lines that don't belong to our destination
        if DestinationNoFilter <> '' then begin
            BufferLine.Copy(Rec, true);
            BufferLine.Reset();
            BufferLine.SetFilter("Destination No.", '<>%1', DestinationNoFilter);
            BufferLine.DeleteAll();
        end;

        RemoveAlreadyLinkedLines();
        Rec.SetCurrentKey("Source Document", "Source No.", "Line Sort Order", "Due Date", "Source Line No.");
        CalcQtyHandled();
        CurrPage.Update(false);
    end;

    local procedure RemoveAlreadyLinkedLines()
    var
        WhseReceiptLine: Record "Warehouse Receipt Line";
        BufferLine: Record "Whse. Source Line Buffer";
    begin
        WhseReceiptLine.SetRange("No.", ReceiptHeader."No.");
        if not WhseReceiptLine.FindSet() then
            exit;

        repeat
            BufferLine.Copy(Rec, true);
            BufferLine.SetRange("Source No.", WhseReceiptLine."Source No.");
            BufferLine.SetRange("Source Line No.", WhseReceiptLine."Source Line No.");
            BufferLine.DeleteAll();
        until WhseReceiptLine.Next() = 0;
    end;

    local procedure SetAllSelected(Value: Boolean)
    var
        BufferLine: Record "Whse. Source Line Buffer";
    begin
        BufferLine.Copy(Rec, true);
        if BufferLine.FindSet(true) then
            repeat
                BufferLine.Selected := Value;
                BufferLine.Modify();
            until BufferLine.Next() = 0;
        CurrPage.Update(false);
    end;

    local procedure SetDocumentSelected(SrcDoc: Enum "Warehouse Activity Source Document"; SrcNo: Code[20]; Value: Boolean)
    var
        BufferLine: Record "Whse. Source Line Buffer";
    begin
        BufferLine.Copy(Rec, true);
        BufferLine.SetRange("Source Document", SrcDoc);
        BufferLine.SetRange("Source No.", SrcNo);
        BufferLine.SetRange("Is Header Line", false);
        if BufferLine.FindSet(true) then
            repeat
                BufferLine.Selected := Value;
                BufferLine.Modify();
            until BufferLine.Next() = 0;
    end;

    local procedure HasSelectedLines(): Boolean
    var
        BufferLine: Record "Whse. Source Line Buffer";
    begin
        BufferLine.Copy(Rec, true);
        BufferLine.SetRange("Is Header Line", false);
        BufferLine.SetRange(Selected, true);
        exit(not BufferLine.IsEmpty());
    end;

    local procedure LoadFromOCR()
    var
        DDTOCRManager: Codeunit "DDT OCR Manager";
        DDTHeader: Record "DDT Document Header";
        DDTLine: Record "DDT Document Line";
        FileInStream: InStream;
        FileName: Text;
        NewEntryNo: Integer;
        ItemNoResolved: Code[20];
        LinesAdded: Integer;
        PurchOrderNo: Code[20];
    begin
        if ReceiptHeader."Location Code" = '' then begin
            Message('Please set a Location Code on the receipt header before loading OCR lines.');
            exit;
        end;

        if ReceiptHeader."Destination No." = '' then begin
            Message('Please set a Destination No. on the receipt header before loading OCR lines.');
            exit;
        end;

        UploadIntoStream('Select DDT Document', '', 'PDF Files (*.pdf)|*.pdf|Image Files (*.jpg;*.png)|*.jpg;*.png|All Files (*.*)|*.*', FileName, FileInStream);
        if FileName = '' then
            exit;

        NewEntryNo := DDTOCRManager.ProcessDocument(FileInStream, FileName);
        if NewEntryNo = 0 then begin
            Message('OCR processing failed. Check the DDT document list for errors.');
            exit;
        end;

        if not DDTHeader.Get(NewEntryNo) then begin
            Message('Could not find the processed DDT record.');
            exit;
        end;

        if DDTHeader.Status = DDTHeader.Status::Error then begin
            Message('OCR processing error: %1', DDTHeader."Error Message");
            exit;
        end;

        DDTLine.Reset();
        DDTLine.SetRange("DDT Entry No.", NewEntryNo);
        if not DDTLine.FindSet() then begin
            Message('No lines extracted. DDT No: %1, Vendor: %2',
                DDTHeader."DDT Document No.", DDTHeader."Vendor No.");
            exit;
        end;

        PurchOrderNo := CreatePurchaseOrderFromDDT(DDTHeader, DDTLine);
        if PurchOrderNo = '' then
            exit;

        Rec.Reset();
        Rec.SetRange("Source No.", DDTDocNo);
        Rec.DeleteAll();

        DDTLine.Reset();
        DDTLine.SetRange("DDT Entry No.", NewEntryNo);
        LinesAdded := 0;
        if DDTLine.FindSet() then
            repeat
                ItemNoResolved := ResolveItemNo(ReceiptHeader."Destination No.", DDTLine."Supplier Item No.");
                InjectIntoBuffer(DDTLine, ItemNoResolved);
                LinesAdded += 1;
            until DDTLine.Next() = 0;

        CurrPage.Update(false);
        Message('%1 lines loaded from OCR. Purchase Order %2 created.', LinesAdded, PurchOrderNo);
    end;

    local procedure CreatePurchaseOrderFromDDT(var DDTHeader: Record "DDT Document Header"; var DDTLine: Record "DDT Document Line"): Code[20]
    var
        PurchHeader: Record "Purchase Header";
        PurchLine: Record "Purchase Line";
        ReleasePurchDoc: Codeunit "Release Purchase Document";
        ResolvedItemNo: Code[20];
        NextLineNo: Integer;
        BuyFromVendorNo: Code[20];
    begin
        if ReceiptHeader."Destionation Type" = ReceiptHeader."Destionation Type"::Vendor then
            BuyFromVendorNo := ReceiptHeader."Destination No."
        else
            BuyFromVendorNo := VendorNo;

        if BuyFromVendorNo = '' then begin
            Message('Cannot create a Purchase Order: no Vendor is linked to this receipt. Set Destination Type to Vendor.');
            exit('');
        end;

        PurchHeader.Init();
        PurchHeader.Validate("Document Type", PurchHeader."Document Type"::Order);
        PurchHeader.Insert(true);
        PurchHeader.Validate("Buy-from Vendor No.", BuyFromVendorNo);
        PurchHeader.Validate("Posting Date", DDTHeader."DDT Document Date");
        PurchHeader.Validate("Document Date", DDTHeader."DDT Document Date");
        PurchHeader.Validate("Order Date", DDTHeader."DDT Document Date");
        PurchHeader.Validate("Location Code", ReceiptHeader."Location Code");
        PurchHeader."Vendor Invoice No." := CopyStr(DDTHeader."DDT Document No.", 1, 35);
        PurchHeader."Vendor Shipment No." := CopyStr(DDTHeader."DDT Document No.", 1, 35);
        PurchHeader.Modify(true);

        NextLineNo := 10000;
        DDTLine.Reset();
        DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
        if DDTLine.FindSet() then
            repeat
                ResolvedItemNo := ResolveItemNo(BuyFromVendorNo, DDTLine."Supplier Item No.");
                if ResolvedItemNo <> '' then begin
                    PurchLine.Init();
                    PurchLine."Document Type" := PurchHeader."Document Type";
                    PurchLine."Document No." := PurchHeader."No.";
                    PurchLine."Line No." := NextLineNo;
                    PurchLine.Validate(Type, PurchLine.Type::Item);
                    PurchLine.Validate("No.", ResolvedItemNo);
                    PurchLine.Validate(Quantity, DDTLine.Quantity);
                    if DDTLine."Unit of Measure" <> '' then
                        PurchLine.Validate("Unit of Measure Code", CopyStr(DDTLine."Unit of Measure", 1, 10));
                    PurchLine.Insert(true);
                    NextLineNo += 10000;

                    // ← write back to DDT line
                    DDTLine."Item No." := ResolvedItemNo;
                    DDTLine.Modify(true);
                end;
            until DDTLine.Next() = 0;

        DDTDocNo := PurchHeader."No.";
        DDTExtDocNo := CopyStr(DDTHeader."DDT Document No.", 1, 35);
        DDTDocDate := DDTHeader."DDT Document Date";

        ReleasePurchDoc.Run(PurchHeader);

        exit(PurchHeader."No.");
    end;

    local procedure ResolveItemNo(VendNo: Code[20]; SupplierItemNo: Code[50]): Code[20]
    var
        ItemVendor: Record "Item Vendor";
        Item: Record Item;
    begin
        if VendNo <> '' then begin
            ItemVendor.SetRange("Vendor No.", VendNo);
            ItemVendor.SetRange("Vendor Item No.", SupplierItemNo);
            if ItemVendor.FindFirst() then
                exit(ItemVendor."Item No.");
        end;
        if Item.Get(SupplierItemNo) then
            exit(Item."No.");

        Message('Could not resolve item: "%1" for vendor "%2"', SupplierItemNo, VendNo); // ← temp debug
        exit('');
    end;

    local procedure InjectIntoBuffer(var DDTLine: Record "DDT Document Line"; ItemNoParam: Code[20])
    var
        NewLine: Record "Whse. Source Line Buffer";
        LastEntryNo: Integer;
        LastSortOrder: Integer;
    begin
        NewLine.Copy(Rec, true);
        NewLine.Reset();
        if NewLine.FindLast() then begin
            LastEntryNo := NewLine."Entry No." + 1;
            LastSortOrder := NewLine."Line Sort Order" + 1;
        end else begin
            LastEntryNo := 1;
            LastSortOrder := 1;
        end;

        while Rec.Get(LastEntryNo) do
            LastEntryNo += 1;

        NewLine.Init();
        NewLine."Entry No." := LastEntryNo;
        NewLine."Session ID" := SessionId();
        NewLine."Source Type" := 39;
        NewLine."Source Subtype" := 1;
        NewLine."Source Line No." := LastEntryNo;
        NewLine."Line Sort Order" := LastSortOrder;
        NewLine."Source Document" := NewLine."Source Document"::"Purchase Order";
        NewLine."Source No." := DDTDocNo;
        NewLine."Is Header Line" := false;
        NewLine."Item No." := ItemNoParam;
        NewLine.Description := DDTLine.Description;
        NewLine.Quantity := DDTLine.Quantity;
        NewLine."Qty. Outstanding" := DDTLine.Quantity;
        NewLine."Qty. to Receive" := DDTLine.Quantity;
        NewLine."Unit of Measure Code" := CopyStr(DDTLine."Unit of Measure", 1, 10);
        NewLine."Due Date" := DDTDocDate;
        NewLine."Posting Date" := DDTDocDate;
        NewLine.Selected := true;
        NewLine."Destination Type" := ReceiptHeader."Destionation Type";
        NewLine."Destination No." := ReceiptHeader."Destination No.";
        NewLine.Insert();
    end;

    local procedure CreateOCRReceiptLines()
    var
        BufferLine: Record "Whse. Source Line Buffer";
        WhseReceiptLine: Record "Warehouse Receipt Line";
        PurchLine: Record "Purchase Line";
        NextLineNo: Integer;
    begin
        if DDTDocNo = '' then
            exit;

        WhseReceiptLine.SetRange("No.", ReceiptHeader."No.");
        if WhseReceiptLine.FindLast() then
            NextLineNo := WhseReceiptLine."Line No." + 10000
        else
            NextLineNo := 10000;

        BufferLine.Copy(Rec, true);
        BufferLine.SetRange("Source Type", 39);
        BufferLine.SetRange("Source No.", DDTDocNo);
        BufferLine.SetRange(Selected, true);
        BufferLine.SetRange("Is Header Line", false);
        if not BufferLine.FindSet() then
            exit;

        repeat
            PurchLine.SetRange("Document Type", PurchLine."Document Type"::Order);
            PurchLine.SetRange("Document No.", DDTDocNo);
            PurchLine.SetRange(Type, PurchLine.Type::Item);
            PurchLine.SetRange("No.", BufferLine."Item No.");
            if PurchLine.FindFirst() then begin
                WhseReceiptLine.Init();
                WhseReceiptLine."No." := ReceiptHeader."No.";
                WhseReceiptLine."Line No." := NextLineNo;
                WhseReceiptLine."Location Code" := ReceiptHeader."Location Code";
                WhseReceiptLine."Source Document" := WhseReceiptLine."Source Document"::"Purchase Order";
                WhseReceiptLine."Source Type" := 39;
                WhseReceiptLine."Source Subtype" := 1;
                WhseReceiptLine."Source No." := DDTDocNo;
                WhseReceiptLine."Source Line No." := PurchLine."Line No.";
                WhseReceiptLine.Validate("Item No.", BufferLine."Item No.");
                WhseReceiptLine.Description := BufferLine.Description;
                WhseReceiptLine.Validate(Quantity, PurchLine.Quantity);
                WhseReceiptLine."Qty. to Receive" := PurchLine.Quantity;
                WhseReceiptLine."Qty. to Receive (Base)" := PurchLine."Quantity (Base)";
                WhseReceiptLine."Unit of Measure Code" := PurchLine."Unit of Measure Code";
                WhseReceiptLine.Insert(true);

                WhseReceiptLine."Qty. to Receive" := PurchLine.Quantity;
                WhseReceiptLine."Qty. to Receive (Base)" := PurchLine."Quantity (Base)";
                WhseReceiptLine.Modify(true);
            end;

            NextLineNo += 10000;
        until BufferLine.Next() = 0;

        ReceiptHeader.Find();
        if DDTDocDate <> 0D then
            ReceiptHeader."Posting Date" := DDTDocDate;
        ReceiptHeader."Vendor Shipment No." := DDTExtDocNo;
        ReceiptHeader.Modify(true);
    end;
}