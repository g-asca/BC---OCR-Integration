codeunit 52001 "DDT BC Matcher"
{

    // Main entry point — call after OCR extraction
    procedure MatchDocument(var DDTHeader: Record "DDT Document Header")
    var
        Vendor: Record Vendor;
    begin
        if DDTHeader.Status <> DDTHeader.Status::Extracted then
            Error('Document must be in Extracted status before matching.');

        // Step 1: resolve vendor from P.IVA
        if not FindVendorByVAT(DDTHeader."Vendor VAT Reg. No.", Vendor) then begin
            DDTHeader.SetError('Vendor not found for P.IVA: ' + DDTHeader."Vendor VAT Reg. No.");
            exit;
        end;

        DDTHeader."Vendor No." := Vendor."No.";
        DDTHeader.Modify();

        // Step 2: find matching open Purchase Order
        if not FindPurchaseOrder(DDTHeader) then begin
            DDTHeader.SetError('No open Purchase Order found for vendor: ' + Vendor."No.");
            exit;
        end;

        // Step 3: match lines
        MatchLines(DDTHeader);

        DDTHeader.Status := DDTHeader.Status::Matched;
        DDTHeader.Modify();
    end;

    local procedure FindVendorByVAT(VATRegNo: Text[30]; var Vendor: Record Vendor): Boolean
    var
        CleanVAT: Text[30];
    begin
        if VATRegNo = '' then
            exit(false);

        // Remove common prefixes like IT, spaces, dots
        CleanVAT := CopyStr(VATRegNo.Replace('IT', '').Replace(' ', '').Replace('.', ''), 1, 30);

        Vendor.SetRange("VAT Registration No.", CleanVAT);
        if Vendor.FindFirst() then
            exit(true);

        // Try with original value
        Vendor.SetRange("VAT Registration No.", VATRegNo);
        exit(Vendor.FindFirst());
    end;

    local procedure FindPurchaseOrder(var DDTHeader: Record "DDT Document Header"): Boolean
    var
        PurchaseHeader: Record "Purchase Header";
    begin
        PurchaseHeader.SetRange("Document Type", PurchaseHeader."Document Type"::Order);
        PurchaseHeader.SetRange("Buy-from Vendor No.", DDTHeader."Vendor No.");
        PurchaseHeader.SetRange(Status, PurchaseHeader.Status::Released);

        // If only one open PO exists for this vendor → auto-match
        if PurchaseHeader.Count = 1 then begin
            PurchaseHeader.FindFirst();
            DDTHeader."Purchase Order No." := PurchaseHeader."No.";
            DDTHeader.Modify();
            exit(true);
        end;

        // Multiple POs → pick the most recent one
        // Operator can override on the card page
        if PurchaseHeader.FindLast() then begin
            DDTHeader."Purchase Order No." := PurchaseHeader."No.";
            DDTHeader.Modify();
            exit(true);
        end;

        exit(false);
    end;

    local procedure MatchLines(var DDTHeader: Record "DDT Document Header")
    var
        DDTLine: Record "DDT Document Line";
        PurchaseLine: Record "Purchase Line";
        DDTItemMapping: Record "DDT Item Mapping";
        ResolvedItemNo: Code[20];
    begin
        DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
        if not DDTLine.FindSet() then
            exit;

        repeat
            // Resolve item number
            ResolvedItemNo := DDTItemMapping.FindItemNo(
                DDTHeader."Vendor No.",
                DDTLine."Supplier Item No.",
                CopyStr(DDTLine.Description, 1, 200));

            if ResolvedItemNo = '' then begin
                DDTLine."Line Matched" := false;
                DDTLine."Match Warning" := 'Item not found: ' + DDTLine."Supplier Item No.";
                DDTLine.Modify();
                continue;
            end;

            DDTLine."Item No." := ResolvedItemNo;

            // Find matching PO line
            PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
            PurchaseLine.SetRange("Document No.", DDTHeader."Purchase Order No.");
            PurchaseLine.SetRange(Type, PurchaseLine.Type::Item);
            PurchaseLine.SetRange("No.", ResolvedItemNo);

            if PurchaseLine.FindFirst() then begin
                DDTLine."PO Line No." := PurchaseLine."Line No.";
                DDTLine."Qty. on PO" := PurchaseLine."Outstanding Quantity";
                DDTLine."Line Matched" := true;

                // Warn if quantity differs
                if DDTLine.Quantity <> PurchaseLine."Outstanding Quantity" then
                    DDTLine."Match Warning" := 'Qty mismatch: bolla=' +
                        Format(DDTLine.Quantity) + ' PO=' +
                        Format(PurchaseLine."Outstanding Quantity");
            end else begin
                DDTLine."Line Matched" := false;
                DDTLine."Match Warning" := 'Item ' + ResolvedItemNo + ' not found on PO ' +
                    DDTHeader."Purchase Order No.";
            end;

            DDTLine.Modify();
        until DDTLine.Next() = 0;
    end;
}