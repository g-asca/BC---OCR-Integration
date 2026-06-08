namespace KeyFor.KF13.Inbound;

using Microsoft.Warehouse.Worksheet;
using Microsoft.Warehouse.Document;
using Microsoft.Warehouse.Activity;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Document;
using Microsoft.Inventory.Transfer;
using Microsoft.Warehouse.Request;

codeunit 52004 "Whse. Inbound Management"
{
    procedure BuildBuffer(var TempBuffer: Record "Whse. Source Line Buffer" temporary; DestType: Enum "Destination Type"; DestNo: Code[20]; WhseReceiptNo: Code[20])
    begin
        TempBuffer.Reset();
        TempBuffer.DeleteAll();

        if DestType = DestType::" " then
            exit;

        case DestType of
            DestType::Vendor:
                FillFromPurchaseOrders(TempBuffer, DestNo, WhseReceiptNo);

            DestType::Customer:
                FillFromSalesReturns(TempBuffer, DestNo, WhseReceiptNo);

            DestType::Location:
                FillFromTransferOrders(TempBuffer, DestNo, WhseReceiptNo);
        end;
    end;

    procedure CreateReceiptLines(var TempBuffer: Record "Whse. Source Line Buffer" temporary; WhseReceiptHeader: Record "Warehouse Receipt Header")
    var
    begin
        TempBuffer.SetRange(Selected, true);
        TempBuffer.SetRange("Is Header Line", false);
        if not TempBuffer.FindSet() then begin
            TempBuffer.SetRange(Selected);
            TempBuffer.SetRange("Is Header Line");
            exit;
        end;

        repeat
            if not ReceiptLineExists(WhseReceiptHeader."No.", TempBuffer."Source Type", TempBuffer."Source No.", TempBuffer."Source Line No.") then
                CreateLineFromSource(TempBuffer, WhseReceiptHeader);
        until TempBuffer.Next() = 0;

        TempBuffer.SetRange(Selected);
        TempBuffer.SetRange("Is Header Line");
    end;

    local procedure CreateLineFromSource(TempBuffer: Record "Whse. Source Line Buffer" temporary; WhseReceiptHeader: Record "Warehouse Receipt Header")
    var
        PurchWhseMgt: Codeunit "Purchases Warehouse Mgt.";
        SalesWhseMgt: Codeunit "Sales Warehouse Mgt.";
        TransWhseMgt: Codeunit "Transfer Warehouse Mgt.";
        PurchLine: Record "Purchase Line";
        SalesLine: Record "Sales Line";
        TransferLine: Record "Transfer Line";
    begin
        case TempBuffer."Source Type" of
            Database::"Purchase Line":
                if PurchLine.Get(TempBuffer."Source Subtype", TempBuffer."Source No.", TempBuffer."Source Line No.") then
                    if PurchWhseMgt.CheckIfPurchLine2ReceiptLine(PurchLine) then begin
                        PurchWhseMgt.PurchLine2ReceiptLine(WhseReceiptHeader, PurchLine);
                        UpdateReceiptLineQty(WhseReceiptHeader."No.", TempBuffer);
                    end;

            Database::"Sales Line":
                if SalesLine.Get(TempBuffer."Source Subtype", TempBuffer."Source No.", TempBuffer."Source Line No.") then
                    if SalesWhseMgt.CheckIfSalesLine2ReceiptLine(SalesLine) then begin
                        SalesWhseMgt.SalesLine2ReceiptLine(WhseReceiptHeader, SalesLine);
                        UpdateReceiptLineQty(WhseReceiptHeader."No.", TempBuffer);
                    end;

            Database::"Transfer Line":
                if TransferLine.Get(TempBuffer."Source No.", TempBuffer."Source Line No.") then
                    if TransWhseMgt.CheckIfTransLine2ReceiptLine(TransferLine) then begin
                        TransWhseMgt.TransLine2ReceiptLine(WhseReceiptHeader, TransferLine);
                        UpdateReceiptLineQty(WhseReceiptHeader."No.", TempBuffer);
                    end;
        end;
    end;

    local procedure UpdateReceiptLineQty(ReceiptNo: Code[20]; TempBuffer: Record "Whse. Source Line Buffer" temporary)
    var
        WhseReceiptLine: Record "Warehouse Receipt Line";
    begin
        WhseReceiptLine.SetRange("No.", ReceiptNo);
        WhseReceiptLine.SetRange("Source Type", TempBuffer."Source Type");
        WhseReceiptLine.SetRange("Source No.", TempBuffer."Source No.");
        WhseReceiptLine.SetRange("Source Line No.", TempBuffer."Source Line No.");
        if WhseReceiptLine.FindFirst() then
            if WhseReceiptLine."Qty. to Receive" <> TempBuffer."Qty. to Receive" then begin
                WhseReceiptLine.Validate("Qty. to Receive", TempBuffer."Qty. to Receive");
                WhseReceiptLine.Modify(true);
            end;
    end;

    local procedure FillFromPurchaseOrders(var TempBuffer: Record "Whse. Source Line Buffer" temporary; VendorNo: Code[20]; WhseReceiptNo: Code[20])
    var
        PurchHeader: Record "Purchase Header";
        PurchLine: Record "Purchase Line";
        HasLines: Boolean;
    begin
        PurchHeader.SetRange("Document Type", PurchHeader."Document Type"::Order);
        PurchHeader.SetRange(Status, PurchHeader.Status::Released);
        if VendorNo <> '' then
            PurchHeader.SetRange("Buy-from Vendor No.", VendorNo);

        if not PurchHeader.FindSet() then
            exit;

        repeat
            HasLines := false;
            PurchLine.SetRange("Document Type", PurchLine."Document Type"::Order);
            PurchLine.SetRange("Document No.", PurchHeader."No.");
            PurchLine.SetRange(Type, PurchLine.Type::Item);
            PurchLine.SetFilter("Outstanding Quantity", '>0');
            if PurchLine.FindSet() then
                repeat
                    if not ReceiptLineExists(WhseReceiptNo, Database::"Purchase Line", PurchLine."Document No.", PurchLine."Line No.") then
                        HasLines := true;
                until (PurchLine.Next() = 0) or HasLines;

            if not HasLines then
                continue;

            AddHeaderLine(
                TempBuffer, 39,
                "Warehouse Activity Source Document"::"Purchase Order",
                PurchHeader."No.",
                "Destination Type"::Vendor,
                PurchHeader."Buy-from Vendor No.",
                PurchHeader."Buy-from Vendor Name"
            );

            PurchLine.SetRange("Document Type", PurchLine."Document Type"::Order);
            PurchLine.SetRange("Document No.", PurchHeader."No.");
            PurchLine.SetRange(Type, PurchLine.Type::Item);
            PurchLine.SetFilter("Outstanding Quantity", '>0');
            if PurchLine.FindSet() then
                repeat
                    if not ReceiptLineExists(WhseReceiptNo, Database::"Purchase Line", PurchLine."Document No.", PurchLine."Line No.") then
                        AddBufferLine(
                            TempBuffer,
                            Database::"Purchase Line",
                            PurchLine."Document Type".AsInteger(),
                            "Warehouse Activity Source Document"::"Purchase Order",
                            PurchLine."Document No.",
                            PurchLine."Line No.",
                            "Destination Type"::Vendor,
                            PurchHeader."Buy-from Vendor No.",
                            PurchLine."No.",
                            PurchLine."Variant Code",
                            PurchLine.Description,
                            PurchLine."Unit of Measure Code",
                            PurchLine.Quantity,
                            PurchLine."Outstanding Quantity",
                            PurchLine."Expected Receipt Date",
                            PurchLine."Order Date",
                            0D,
                            ''
                        );
                until PurchLine.Next() = 0;
        until PurchHeader.Next() = 0;
    end;

    local procedure FillFromSalesReturns(var TempBuffer: Record "Whse. Source Line Buffer" temporary; CustomerNo: Code[20]; WhseReceiptNo: Code[20])
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        HasLines: Boolean;
    begin
        SalesHeader.SetRange("Document Type", SalesHeader."Document Type"::"Return Order");
        SalesHeader.SetRange(Status, SalesHeader.Status::Released);
        if CustomerNo <> '' then
            SalesHeader.SetRange("Sell-to Customer No.", CustomerNo);

        if not SalesHeader.FindSet() then
            exit;

        repeat
            HasLines := false;
            SalesLine.SetRange("Document Type", SalesLine."Document Type"::"Return Order");
            SalesLine.SetRange("Document No.", SalesHeader."No.");
            SalesLine.SetRange(Type, SalesLine.Type::Item);
            SalesLine.SetFilter("Outstanding Quantity", '>0');
            if SalesLine.FindSet() then
                repeat
                    if not ReceiptLineExists(WhseReceiptNo, Database::"Sales Line", SalesLine."Document No.", SalesLine."Line No.") then
                        HasLines := true;
                until (SalesLine.Next() = 0) or HasLines;

            if not HasLines then
                continue;

            AddHeaderLine(
                TempBuffer, 37,
                "Warehouse Activity Source Document"::"Sales Return Order",
                SalesHeader."No.",
                "Destination Type"::Customer,
                SalesHeader."Sell-to Customer No.",
                SalesHeader."Sell-to Customer Name"
            );

            SalesLine.SetRange("Document Type", SalesLine."Document Type"::"Return Order");
            SalesLine.SetRange("Document No.", SalesHeader."No.");
            SalesLine.SetRange(Type, SalesLine.Type::Item);
            SalesLine.SetFilter("Outstanding Quantity", '>0');
            if SalesLine.FindSet() then
                repeat
                    if not ReceiptLineExists(WhseReceiptNo, Database::"Sales Line", SalesLine."Document No.", SalesLine."Line No.") then
                        AddBufferLine(
                            TempBuffer,
                            Database::"Sales Line",
                            SalesLine."Document Type".AsInteger(),
                            "Warehouse Activity Source Document"::"Sales Return Order",
                            SalesLine."Document No.",
                            SalesLine."Line No.",
                            "Destination Type"::Customer,
                            SalesHeader."Sell-to Customer No.",
                            SalesLine."No.",
                            SalesLine."Variant Code",
                            SalesLine.Description,
                            SalesLine."Unit of Measure Code",
                            SalesLine.Quantity,
                            SalesLine."Outstanding Quantity",
                            SalesLine."Shipment Date",
                            0D,
                            0D,
                            ''
                        );
                until SalesLine.Next() = 0;
        until SalesHeader.Next() = 0;
    end;

    local procedure FillFromTransferOrders(var TempBuffer: Record "Whse. Source Line Buffer" temporary; LocationCode: Code[20]; WhseReceiptNo: Code[20])
    var
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        HasLines: Boolean;
    begin
        TransferHeader.SetRange(Status, TransferHeader.Status::Released);
        if LocationCode <> '' then
            TransferHeader.SetRange("Transfer-to Code", LocationCode);

        if not TransferHeader.FindSet() then
            exit;

        repeat
            HasLines := false;
            TransferLine.SetRange("Document No.", TransferHeader."No.");
            TransferLine.SetFilter("Outstanding Quantity", '>0');
            if TransferLine.FindSet() then
                repeat
                    if not ReceiptLineExists(WhseReceiptNo, Database::"Transfer Line", TransferLine."Document No.", TransferLine."Line No.") then
                        HasLines := true;
                until (TransferLine.Next() = 0) or HasLines;

            if not HasLines then
                continue;

            AddHeaderLine(
                TempBuffer, 5741,
                "Warehouse Activity Source Document"::"Inbound Transfer",
                TransferHeader."No.",
                "Destination Type"::Location,
                TransferHeader."Transfer-to Code",
                TransferHeader."Transfer-to Code"
            );

            TransferLine.SetRange("Document No.", TransferHeader."No.");
            TransferLine.SetFilter("Outstanding Quantity", '>0');
            if TransferLine.FindSet() then
                repeat
                    if not ReceiptLineExists(WhseReceiptNo, Database::"Transfer Line", TransferLine."Document No.", TransferLine."Line No.") then
                        AddBufferLine(
                            TempBuffer,
                            Database::"Transfer Line",
                            0,
                            "Warehouse Activity Source Document"::"Inbound Transfer",
                            TransferLine."Document No.",
                            TransferLine."Line No.",
                            "Destination Type"::Location,
                            TransferHeader."Transfer-to Code",
                            TransferLine."Item No.",
                            TransferLine."Variant Code",
                            TransferLine.Description,
                            TransferLine."Unit of Measure Code",
                            TransferLine.Quantity,
                            TransferLine."Outstanding Quantity",
                            TransferLine."Receipt Date",
                            0D,
                            0D,
                            ''
                        );
                until TransferLine.Next() = 0;
        until TransferHeader.Next() = 0;
    end;

    local procedure AddHeaderLine(
        var TempBuffer: Record "Whse. Source Line Buffer" temporary;
        SourceType: Integer;
        SourceDocument: Enum "Warehouse Activity Source Document";
        SourceNo: Code[20];
        DestType: Enum "Destination Type";
        DestNo: Code[20];
        HeaderDescription: Text[100]
    )
    var
        NextEntryNo: Integer;
    begin
        if TempBuffer.FindLast() then
            NextEntryNo := TempBuffer."Entry No." + 1
        else
            NextEntryNo := 1;

        TempBuffer.Init();
        TempBuffer."Entry No." := NextEntryNo;
        TempBuffer."Is Header Line" := true;
        TempBuffer."Line Sort Order" := 0;
        TempBuffer."Source Type" := SourceType;
        TempBuffer."Source Document" := SourceDocument;
        TempBuffer."Source No." := SourceNo;
        TempBuffer."Source Line No." := 0;
        TempBuffer."Destination Type" := DestType;
        TempBuffer."Destination No." := DestNo;
        TempBuffer.Description := CopyStr(HeaderDescription, 1, MaxStrLen(TempBuffer.Description));
        TempBuffer.Selected := false;
        TempBuffer.Insert();
    end;

    local procedure AddBufferLine(
        var TempBuffer: Record "Whse. Source Line Buffer" temporary;
        SourceType: Integer;
        SourceSubtype: Integer;
        SourceDocument: Enum "Warehouse Activity Source Document";
        SourceNo: Code[20];
        SourceLineNo: Integer;
        DestType: Enum "Destination Type";
        DestNo: Code[20];
        ItemNo: Code[20];
        VariantCode: Code[10];
        Descr: Text[100];
        UoMCode: Code[10];
        Qty: Decimal;
        QtyOutstanding: Decimal;
        DueDate: Date;
        DocumentDate: Date;
        PostingDate: Date;
        ExtDocNo: Code[35]
    )
    var
        NextEntryNo: Integer;
    begin
        if TempBuffer.FindLast() then
            NextEntryNo := TempBuffer."Entry No." + 1
        else
            NextEntryNo := 1;

        TempBuffer.Init();
        TempBuffer."Entry No." := NextEntryNo;
        TempBuffer."Is Header Line" := false;
        TempBuffer."Line Sort Order" := 1;
        TempBuffer."Source Type" := SourceType;
        TempBuffer."Source Subtype" := SourceSubtype;
        TempBuffer."Source Document" := SourceDocument;
        TempBuffer."Source No." := SourceNo;
        TempBuffer."Source Line No." := SourceLineNo;
        TempBuffer."Destination Type" := DestType;
        TempBuffer."Destination No." := DestNo;
        TempBuffer."Item No." := ItemNo;
        TempBuffer."Variant Code" := VariantCode;
        TempBuffer.Description := Descr;
        TempBuffer."Unit of Measure Code" := UoMCode;
        TempBuffer.Quantity := Qty;
        TempBuffer."Qty. Outstanding" := QtyOutstanding;
        TempBuffer."Qty. to Receive" := QtyOutstanding;
        TempBuffer."Due Date" := DueDate;
        TempBuffer."Document Date" := DocumentDate;
        TempBuffer."Posting Date" := PostingDate;
        TempBuffer."External Document No." := CopyStr(ExtDocNo, 1, MaxStrLen(TempBuffer."External Document No."));
        TempBuffer.Selected := false;
        TempBuffer.Insert();
    end;

    local procedure ReceiptLineExists(ReceiptNo: Code[20]; SourceType: Integer; SourceNo: Code[20]; SourceLineNo: Integer): Boolean
    var
        WhseReceiptLine: Record "Warehouse Receipt Line";
    begin
        if ReceiptNo = '' then
            exit(false);
        WhseReceiptLine.SetRange("No.", ReceiptNo);
        WhseReceiptLine.SetRange("Source Type", SourceType);
        WhseReceiptLine.SetRange("Source No.", SourceNo);
        WhseReceiptLine.SetRange("Source Line No.", SourceLineNo);
        exit(not WhseReceiptLine.IsEmpty());
    end;
}
