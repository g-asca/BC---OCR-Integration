codeunit 52002 "DDT Receipt Creator"
{
    procedure CreateWarehouseReceipt(var DDTHeader: Record "DDT Document Header")
    var
        PurchaseHeader: Record "Purchase Header";
        WhseReceiptHeader: Record "Warehouse Receipt Header";
        WhseReceiptLine: Record "Warehouse Receipt Line";
        UseMatchedLines: Boolean;
    begin
        // Accept both Extracted (auto path) and Matched (manual matching path)
        if not (DDTHeader.Status in [DDTHeader.Status::Extracted, DDTHeader.Status::Matched]) then
            Error('Document must be in Extracted or Matched status before creating a Warehouse Receipt.');

        if DDTHeader."Vendor No." = '' then
            Error('Please set a Vendor No. on the DDT document before creating a Warehouse Receipt.');

        // If user has manually matched DDT lines to PO lines, take that path verbatim.
        UseMatchedLines := (DDTHeader.Status = DDTHeader.Status::Matched) and HasMatchedLines(DDTHeader);

        if UseMatchedLines then begin
            if DDTHeader."Purchase Order No." = '' then
                Error('Nessun Purchase Order trovato per il fornitore %1.\Imposta manualmente il Purchase Order No. sulla DDT Card.',
                    DDTHeader."Vendor No.");

            if not PurchaseHeader.Get(PurchaseHeader."Document Type"::Order, DDTHeader."Purchase Order No.") then
                Error('Purchase Order %1 non trovato in BC.', DDTHeader."Purchase Order No.");
        end else begin
            // Auto path — create / sync the PO from the DDT
            if DDTHeader."Purchase Order No." = '' then
                DDTHeader."Purchase Order No." := CreatePurchaseOrder(DDTHeader)
            else
                EnsurePurchaseOrderMatchesDDT(DDTHeader);

            PurchaseHeader.Get(PurchaseHeader."Document Type"::Order, DDTHeader."Purchase Order No.");
        end;

        // Create Warehouse Receipt Header (no series assigns the No.)
        WhseReceiptHeader.Init();
        WhseReceiptHeader."No." := '';
        WhseReceiptHeader."Location Code" := GetLocationFromPO(PurchaseHeader);
        WhseReceiptHeader."Posting Date" := DDTHeader."DDT Document Date";
        WhseReceiptHeader."Vendor Shipment No." := DDTHeader."DDT Document No.";
        WhseReceiptHeader.Insert(true);

        if UseMatchedLines then
            CreateLinesFromMatchedDDT(DDTHeader, WhseReceiptHeader)
        else
            CreateLinesFromPurchaseOrder(DDTHeader, WhseReceiptHeader);

        // Validate something was actually created
        WhseReceiptLine.SetRange("No.", WhseReceiptHeader."No.");
        if WhseReceiptLine.IsEmpty() then begin
            WhseReceiptHeader.Delete(true);
            Error(
              'Purchase Order %1 does not require a Warehouse Receipt at its location, or all lines have already been received.',
              DDTHeader."Purchase Order No.");
        end;

        if not UseMatchedLines then
            UpdateQtyToReceiveFromDDT(DDTHeader, WhseReceiptHeader);

        // Link back to DDT
        DDTHeader."Warehouse Receipt No." := WhseReceiptHeader."No.";
        DDTHeader.Status := DDTHeader.Status::ReadyToPost;
        DDTHeader.Modify();

        Message('Warehouse Receipt %1 created. Review and post from Warehouse Receipts.', WhseReceiptHeader."No.");
        Page.Run(Page::"Warehouse Receipt", WhseReceiptHeader);
    end;

    // =====================================================================
    // PATH A: build lines from manually matched DDT lines
    // =====================================================================

    local procedure HasMatchedLines(DDTHeader: Record "DDT Document Header"): Boolean
    var
        DDTLine: Record "DDT Document Line";
    begin
        DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
        DDTLine.SetRange("Line Matched", true);
        exit(not DDTLine.IsEmpty());
    end;

    local procedure CreateLinesFromMatchedDDT(
        var DDTHeader: Record "DDT Document Header";
        var WhseReceiptHeader: Record "Warehouse Receipt Header")
    var
        DDTLine: Record "DDT Document Line";
        PurchaseLine: Record "Purchase Line";
        WhseReceiptLine: Record "Warehouse Receipt Line";
        LineNo: Integer;
    begin
        LineNo := 10000;
        DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
        DDTLine.SetRange("Line Matched", true);
        if not DDTLine.FindSet() then
            exit;

        repeat
            if not PurchaseLine.Get(
                PurchaseLine."Document Type"::Order,
                DDTHeader."Purchase Order No.",
                DDTLine."PO Line No.")
            then
                Error('Purchase Order line %1 referenced by DDT line %2 was not found.',
                    DDTLine."PO Line No.", DDTLine."Line No.");

            WhseReceiptLine.Init();
            WhseReceiptLine."No." := WhseReceiptHeader."No.";
            WhseReceiptLine."Line No." := LineNo;
            WhseReceiptLine."Source Type" := Database::"Purchase Line";
            WhseReceiptLine."Source Subtype" := 1; // Order
            WhseReceiptLine."Source No." := DDTHeader."Purchase Order No.";
            WhseReceiptLine."Source Line No." := DDTLine."PO Line No.";
            WhseReceiptLine."Source Document" := WhseReceiptLine."Source Document"::"Purchase Order";
            WhseReceiptLine."Item No." := DDTLine."Item No.";
            WhseReceiptLine.Description := CopyStr(DDTLine.Description, 1, MaxStrLen(WhseReceiptLine.Description));
            WhseReceiptLine."Location Code" := WhseReceiptHeader."Location Code";
            WhseReceiptLine.Quantity := PurchaseLine."Outstanding Quantity";
            WhseReceiptLine."Qty. to Receive" := DDTLine.Quantity;
            WhseReceiptLine."Unit of Measure Code" := PurchaseLine."Unit of Measure Code";
            WhseReceiptLine."Qty. per Unit of Measure" := PurchaseLine."Qty. per Unit of Measure";
            WhseReceiptLine.Insert(true);

            LineNo += 10000;
        until DDTLine.Next() = 0;
    end;

    // =====================================================================
    // PATH B: build lines from the Purchase Order using standard mgmt codeunit
    // =====================================================================

    local procedure CreateLinesFromPurchaseOrder(
        var DDTHeader: Record "DDT Document Header";
        var WhseReceiptHeader: Record "Warehouse Receipt Header")
    var
        PurchaseLine: Record "Purchase Line";
        PurchWhseMgt: Codeunit "Purchases Warehouse Mgt.";
        LineCreated: Boolean;
    begin
        PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
        PurchaseLine.SetRange("Document No.", DDTHeader."Purchase Order No.");
        PurchaseLine.SetRange(Type, PurchaseLine.Type::Item);
        PurchaseLine.SetFilter("Outstanding Quantity", '>0');

        if PurchaseLine.FindSet() then
            repeat
                PurchWhseMgt.PurchLine2ReceiptLine(WhseReceiptHeader, PurchaseLine);
                LineCreated := true;
            until PurchaseLine.Next() = 0;

        if not LineCreated then begin
            WhseReceiptHeader.Delete(true);
            Error(
              'No warehouse receipt lines could be created for Purchase Order %1. Make sure the location requires a Warehouse Receipt and the order is released.',
              DDTHeader."Purchase Order No.");
        end;
    end;

    // =====================================================================
    // PURCHASE ORDER CREATION / SYNC
    // =====================================================================

    local procedure CreatePurchaseOrder(var DDTHeader: Record "DDT Document Header"): Code[20]
    var
        PurchaseHeader: Record "Purchase Header";
        ReleasePurchDoc: Codeunit "Release Purchase Document";
    begin
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Order;
        PurchaseHeader."No." := '';
        PurchaseHeader.Insert(true);

        PurchaseHeader.Validate("Buy-from Vendor No.", DDTHeader."Vendor No.");
        if DDTHeader."DDT Document Date" <> 0D then
            PurchaseHeader.Validate("Order Date", DDTHeader."DDT Document Date");
        PurchaseHeader."Vendor Order No." :=
            CopyStr(DDTHeader."DDT Document No.", 1, MaxStrLen(PurchaseHeader."Vendor Order No."));
        PurchaseHeader.Modify(true);

        AddMissingPOLinesFromDDT(DDTHeader, PurchaseHeader);

        ReleasePurchDoc.Run(PurchaseHeader);

        DDTHeader."Purchase Order No." := PurchaseHeader."No.";
        DDTHeader.Modify();

        exit(PurchaseHeader."No.");
    end;

    local procedure EnsurePurchaseOrderMatchesDDT(var DDTHeader: Record "DDT Document Header")
    var
        PurchaseHeader: Record "Purchase Header";
        ReleasePurchDoc: Codeunit "Release Purchase Document";
    begin
        PurchaseHeader.Get(PurchaseHeader."Document Type"::Order, DDTHeader."Purchase Order No.");

        if PurchaseHeader."Buy-from Vendor No." <> DDTHeader."Vendor No." then
            Error(
              'Purchase Order %1 belongs to vendor %2, but DDT %3 is for vendor %4.',
              PurchaseHeader."No.",
              PurchaseHeader."Buy-from Vendor No.",
              DDTHeader."DDT Document No.",
              DDTHeader."Vendor No.");

        if PurchaseHeader.Status = PurchaseHeader.Status::Released then
            ReopenPurchaseOrder(PurchaseHeader);

        AddMissingPOLinesFromDDT(DDTHeader, PurchaseHeader);

        PurchaseHeader.Get(PurchaseHeader."Document Type"::Order, DDTHeader."Purchase Order No.");
        if PurchaseHeader.Status <> PurchaseHeader.Status::Released then
            ReleasePurchDoc.Run(PurchaseHeader);
    end;

    local procedure AddMissingPOLinesFromDDT(var DDTHeader: Record "DDT Document Header"; var PurchaseHeader: Record "Purchase Header")
    var
        PurchaseLine: Record "Purchase Line";
        DDTLine: Record "DDT Document Line";
        ExistingPOLine: Record "Purchase Line";
        ItemNo: Code[20];
        NextLineNo: Integer;
        SkippedLines: Text;
    begin
        NextLineNo := GetNextPurchaseLineNo(PurchaseHeader);

        DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
        if DDTLine.FindSet() then
            repeat
                ItemNo := GetOrCreateItemFromDDTLine(DDTHeader."Vendor No.", DDTLine);

                if ItemNo = '' then begin
                    SkippedLines += '\- Line ' + Format(DDTLine."Line No.") + ': ' + DDTLine.Description + ' (supplier code: ' + DDTLine."Supplier Item No." + ')';
                end else begin
                    // TESTING FIX: ensure item has posting groups before creating PO line
                    EnsureItemPostingGroups(ItemNo);

                    ExistingPOLine.Reset();
                    ExistingPOLine.SetRange("Document Type", ExistingPOLine."Document Type"::Order);
                    ExistingPOLine.SetRange("Document No.", PurchaseHeader."No.");
                    ExistingPOLine.SetRange(Type, ExistingPOLine.Type::Item);
                    ExistingPOLine.SetRange("No.", ItemNo);

                    if not ExistingPOLine.FindFirst() then begin
                        PurchaseLine.Init();
                        PurchaseLine."Document Type" := PurchaseLine."Document Type"::Order;
                        PurchaseLine."Document No." := PurchaseHeader."No.";
                        PurchaseLine."Line No." := NextLineNo;
                        PurchaseLine.Insert(true);
                        PurchaseLine.Validate(Type, PurchaseLine.Type::Item);
                        PurchaseLine.Validate("No.", ItemNo);
                        if DDTLine.Quantity <> 0 then
                            PurchaseLine.Validate(Quantity, DDTLine.Quantity);
                        if DDTLine."Unit of Measure" <> '' then
                            PurchaseLine.Validate("Unit of Measure Code",
                                CopyStr(DDTLine."Unit of Measure", 1, MaxStrLen(PurchaseLine."Unit of Measure Code")));
                        PurchaseLine.Modify(true);
                        NextLineNo += 10000;
                    end;
                end;
            until DDTLine.Next() = 0;

        if SkippedLines <> '' then
            Message('Warning: the following DDT lines were skipped (no BC item mapping found).\Set up Item Vendor Catalogue for vendor %1 or fill Item No. manually:\%2',
                DDTHeader."Vendor No.", SkippedLines);
    end;

    local procedure EnsureItemPostingGroups(ItemNo: Code[20])
    var
        Item: Record Item;
        RefItem: Record Item;
    begin
        if not Item.Get(ItemNo) then
            exit;
        if (Item."Gen. Prod. Posting Group" <> '') and
           (Item."VAT Prod. Posting Group" <> '') and
           (Item."Inventory Posting Group" <> '') then
            exit; // already complete, nothing to do

        // Find first item that has all posting groups set as reference
        RefItem.SetFilter("Gen. Prod. Posting Group", '<>%1', '');
        RefItem.SetFilter("VAT Prod. Posting Group", '<>%1', '');
        RefItem.SetFilter("Inventory Posting Group", '<>%1', '');
        if not RefItem.FindFirst() then
            exit; // no reference item found, will still fail but gracefully

        if Item."Gen. Prod. Posting Group" = '' then
            Item."Gen. Prod. Posting Group" := RefItem."Gen. Prod. Posting Group";
        if Item."VAT Prod. Posting Group" = '' then
            Item."VAT Prod. Posting Group" := RefItem."VAT Prod. Posting Group";
        if Item."Inventory Posting Group" = '' then
            Item."Inventory Posting Group" := RefItem."Inventory Posting Group";
        Item.Modify();
    end;

    local procedure ResolveItemNo(VendorNo: Code[20]; DDTLine: Record "DDT Document Line"): Code[20]
    var
        ItemVendor: Record "Item Vendor";
        Item: Record Item;
        SupplierCode: Code[20];
    begin
        // 1. Direct BC Item No. set on the DDT line
        if DDTLine."Item No." <> '' then
            exit(DDTLine."Item No.");

        SupplierCode := CopyStr(DDTLine."Supplier Item No.", 1, MaxStrLen(SupplierCode));

        if SupplierCode <> '' then begin
            // 2. Item Vendor catalogue lookup (vendor-specific)
            ItemVendor.SetRange("Vendor No.", VendorNo);
            ItemVendor.SetRange("Vendor Item No.", SupplierCode);
            if ItemVendor.FindFirst() then
                exit(ItemVendor."Item No.");

            // 3. Fallback: supplier code matches a BC Item No. directly
            if Item.Get(SupplierCode) then
                exit(Item."No.");
        end;

        exit('');
    end;


    local procedure GetOrCreateItemFromDDTLine(VendorNo: Code[20]; DDTLine: Record "DDT Document Line"): Code[20]
    var
        Item: Record Item;
        ItemVendor: Record "Item Vendor";
        SupplierCode: Code[20];
    begin
        // 1. Direct BC Item No. set on the DDT line
        if DDTLine."Item No." <> '' then
            exit(DDTLine."Item No.");

        SupplierCode := CopyStr(DDTLine."Supplier Item No.", 1, MaxStrLen(SupplierCode));

        if SupplierCode <> '' then begin
            // 2. Item Vendor catalogue lookup
            ItemVendor.SetRange("Vendor No.", VendorNo);
            ItemVendor.SetRange("Vendor Item No.", SupplierCode);
            if ItemVendor.FindFirst() then
                exit(ItemVendor."Item No.");

            // 3. Supplier code matches existing BC item directly
            if Item.Get(SupplierCode) then
                exit(Item."No.");
        end;

        // 4. Auto-create item from DDT line
        exit(CreateItemFromDDTLine(DDTLine));
    end;

    local procedure CreateItemFromDDTLine(DDTLine: Record "DDT Document Line"): Code[20]
    var
        Item: Record Item;
        ItemNo: Code[20];
    begin
        // Use supplier code as item no., or generate a new one
        ItemNo := CopyStr(DDTLine."Supplier Item No.", 1, MaxStrLen(Item."No."));
        if ItemNo = '' then
            ItemNo := CopyStr(DDTLine.Description, 1, MaxStrLen(Item."No."));

        // Safety: if that no. somehow already exists, bail out
        if Item.Get(ItemNo) then
            exit(Item."No.");

        Item.Init();
        Item."No." := ItemNo;
        Item.Insert(true);

        Item.Validate(Description, CopyStr(DDTLine.Description, 1, MaxStrLen(Item.Description)));
        Item.Validate(Type, Item.Type::Inventory);  // or ::Service depending on your setup

        if DDTLine."Unit of Measure" <> '' then
            Item.Validate(
                "Base Unit of Measure",
                CopyStr(DDTLine."Unit of Measure", 1, MaxStrLen(Item."Base Unit of Measure")));

        Item.Modify(true);

        exit(Item."No.");
    end;

    local procedure UpdateQtyToReceiveFromDDT(
        var DDTHeader: Record "DDT Document Header";
        var WhseReceiptHeader: Record "Warehouse Receipt Header")
    var
        DDTLine: Record "DDT Document Line";
        WhseReceiptLine: Record "Warehouse Receipt Line";
        QtyToSet: Decimal;
    begin
        DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
        DDTLine.SetCurrentKey("Line No.");
        if not DDTLine.FindSet() then
            exit;

        WhseReceiptLine.SetRange("No.", WhseReceiptHeader."No.");
        WhseReceiptLine.SetCurrentKey("Line No.");
        if not WhseReceiptLine.FindSet() then
            exit;

        repeat
            if DDTLine.Quantity > WhseReceiptLine.Quantity then
                QtyToSet := WhseReceiptLine.Quantity
            else
                QtyToSet := DDTLine.Quantity;

            if QtyToSet <> WhseReceiptLine."Qty. to Receive" then begin
                WhseReceiptLine.Validate("Qty. to Receive", QtyToSet);
                WhseReceiptLine.Modify(true);
            end;

            if WhseReceiptLine.Next() = 0 then
                exit;
        until DDTLine.Next() = 0;
    end;

    local procedure GetLocationFromPO(PurchaseHeader: Record "Purchase Header"): Code[10]
    var
        PurchaseLine: Record "Purchase Line";
    begin
        PurchaseLine.SetRange("Document Type", PurchaseHeader."Document Type");
        PurchaseLine.SetRange("Document No.", PurchaseHeader."No.");
        PurchaseLine.SetRange(Type, PurchaseLine.Type::Item);
        if PurchaseLine.FindFirst() then
            exit(PurchaseLine."Location Code");
        exit('');
    end;

    local procedure GetNextPurchaseLineNo(PurchaseHeader: Record "Purchase Header"): Integer
    var
        PurchaseLine: Record "Purchase Line";
    begin
        PurchaseLine.SetRange("Document Type", PurchaseHeader."Document Type");
        PurchaseLine.SetRange("Document No.", PurchaseHeader."No.");
        if PurchaseLine.FindLast() then
            exit(PurchaseLine."Line No." + 10000);

        exit(10000);
    end;

    local procedure ReopenPurchaseOrder(var PurchaseHeader: Record "Purchase Header")
    var
        ReopenPurchDoc: Codeunit "Release Purchase Document";
    begin
        ReopenPurchDoc.Reopen(PurchaseHeader);
        PurchaseHeader.Get(PurchaseHeader."Document Type", PurchaseHeader."No.");
    end;
}