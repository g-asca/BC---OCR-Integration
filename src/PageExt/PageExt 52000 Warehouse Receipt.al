namespace KeyFor.KF13.Inbound;

using Microsoft.Warehouse.Document;
using Microsoft.Inventory.Item.Catalog;

pageextension 52000 "Warehouse Receipt" extends "Warehouse Receipt"
{
    layout
    {
        addlast(General)
        {
            field("Destionation Type"; Rec."Destionation Type")
            {
                ApplicationArea = All;
                trigger OnValidate()
                begin
                    Rec."Destination No." := '';
                    Rec.Modify(true);
                end;
            }

            field("Destination No."; Rec."Destination No.")
            {
                ApplicationArea = All;
            }
        }
    }

    actions
    {
        addlast(Processing)
        {
            action(GetSourceDocumentLines)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Get Source Document Lines', ITA = 'Prendi righe documenti origine';
                Image = SelectEntries;
                ToolTipML = ENU = 'Open the dialog to select source document lines to add to this receipt.',
                            ITA = 'Apre la finestra per selezionare le righe dei documenti origine da aggiungere al carico.';

                trigger OnAction()
                var
                    SourceLinesPage: Page "Whse. Source Lines Buffer";
                begin
                    CurrPage.SaveRecord();
                    Rec.Find();
                    SourceLinesPage.SetReceiptHeader(Rec);
                    SourceLinesPage.RunModal();
                    CurrPage.Update(false);
                end;
            }

            action(LoadOCR)
            {
                ApplicationArea = All;
                CaptionML = ENU = 'Load OCR', ITA = 'Carica OCR';
                Image = Import;
                ToolTipML = ENU = 'Load items from extracted DDT OCR documents.',
                            ITA = 'Carica articoli dai documenti DDT estratti via OCR.';

                trigger OnAction()
                begin
                    LoadFromOCR();
                end;
            }
        }

        addfirst(Category_Category8)
        {
            actionref(GetSourceDocumentLines_Promoted; GetSourceDocumentLines) { }
            actionref(LoadOCR_Promoted; LoadOCR) { }
        }
    }

    local procedure LoadFromOCR()
    var
        DDTHeader: Record "DDT Document Header";
        DDTLine: Record "DDT Document Line";
        TempBuffer: Record "DDT OCR Item Buffer" temporary;
        BufferPage: Page "DDT OCR Item Buffer";
        EntryNo: Integer;
        ItemNo: Code[20];
    begin
        DDTHeader.SetRange(Status, DDTHeader.Status::Extracted);
        if not DDTHeader.FindSet() then begin
            Message('No extracted DDT documents found.');
            exit;
        end;

        EntryNo := 0;
        repeat
            DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
            if DDTLine.FindSet() then
                repeat
                    EntryNo += 1;
                    TempBuffer.Init();
                    TempBuffer."Entry No." := EntryNo;
                    TempBuffer."DDT Entry No." := DDTHeader."Entry No.";
                    TempBuffer."Line No." := DDTLine."Line No.";
                    TempBuffer."DDT Doc No." := CopyStr(DDTHeader."DDT Document No.", 1, 20);
                    TempBuffer."DDT Doc Date" := DDTHeader."DDT Document Date";
                    TempBuffer.Description := DDTLine.Description;
                    TempBuffer.Quantity := DDTLine.Quantity;
                    TempBuffer."Unit of Measure" := CopyStr(DDTLine."Unit of Measure", 1, 10);
                    ItemNo := ResolveItemNo(DDTHeader."Vendor No.", DDTLine."Supplier Item No.");
                    TempBuffer."Item No." := ItemNo;
                    TempBuffer.Insert();
                until DDTLine.Next() = 0;
        until DDTHeader.Next() = 0;

        if TempBuffer.IsEmpty() then begin
            Message('No lines found in extracted DDT documents.');
            exit;
        end;

        // Loop through each item one by one, show buffer dialog
        if TempBuffer.FindSet() then
            repeat
                Clear(BufferPage);
                BufferPage.SetRecord(TempBuffer);
                if BufferPage.RunModal() = Action::OK then begin
                    BufferPage.GetRecord(TempBuffer);
                    if TempBuffer."Item No." <> '' then
                        AddLineToReceipt(TempBuffer);
                end;
            until TempBuffer.Next() = 0;

        CurrPage.Update(false);
        Message('OCR lines loaded.');
    end;

    local procedure ResolveItemNo(VendorNo: Code[20]; SupplierItemNo: Code[50]): Code[20]
    var
        ItemVendor: Record "Item Vendor";
    begin
        ItemVendor.SetCurrentKey("Vendor No.", "Vendor Item No.");
        ItemVendor.SetRange("Vendor No.", VendorNo);
        ItemVendor.SetRange("Vendor Item No.", SupplierItemNo);
        if ItemVendor.FindFirst() then
            exit(ItemVendor."Item No.");
        exit('');
    end;

    local procedure AddLineToReceipt(var Buffer: Record "DDT OCR Item Buffer" temporary)
    var
        WhseReceiptLine: Record "Warehouse Receipt Line";
        NextLineNo: Integer;
    begin
        WhseReceiptLine.SetRange("No.", Rec."No.");
        if WhseReceiptLine.FindLast() then
            NextLineNo := WhseReceiptLine."Line No." + 10000
        else
            NextLineNo := 10000;

        WhseReceiptLine.Init();
        WhseReceiptLine."No." := Rec."No.";
        WhseReceiptLine."Line No." := NextLineNo;
        WhseReceiptLine.Validate("Item No.", Buffer."Item No.");
        if Buffer.Quantity <> 0 then
            WhseReceiptLine.Validate(Quantity, Buffer.Quantity);
        if Buffer."Unit of Measure" <> '' then
            WhseReceiptLine.Validate("Unit of Measure Code", Buffer."Unit of Measure");
        WhseReceiptLine.Insert(true);
    end;
}