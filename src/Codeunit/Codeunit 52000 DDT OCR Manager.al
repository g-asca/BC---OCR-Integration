codeunit 52000 "DDT OCR Manager"
{
    // =========================================================================
    // PUBLIC PROCEDURES
    // =========================================================================

    procedure ProcessDocument(var FileInStream: InStream; FileName: Text): Integer
    var
        DDTHeader: Record "DDT Document Header";
        TempBlob: Codeunit "Temp Blob";
        BlobOutStream: OutStream;
        BlobInStream: InStream;
    begin
        DDTHeader.Init();
        DDTHeader."File Name" := CopyStr(FileName, 1, 250);
        DDTHeader.Insert(true);

        TempBlob.CreateOutStream(BlobOutStream);
        CopyStream(BlobOutStream, FileInStream);
        TempBlob.CreateInStream(BlobInStream);

        SubmitToAzure(DDTHeader, BlobInStream, FileName);
        exit(DDTHeader."Entry No.");
    end;

    procedure DeleteAllDDTRecords()
    var
        DDTHeader: Record "DDT Document Header";
        DDTLine: Record "DDT Document Line";
    begin
        if not Confirm('Sei sicuro di voler eliminare TUTTI i documenti DDT e le relative righe?', false) then
            exit;
        DDTLine.DeleteAll();
        DDTHeader.DeleteAll();
        Message('Tutti i record DDT sono stati eliminati.');
    end;

    procedure DeleteSelectedDDT(var DDTHeader: Record "DDT Document Header")
    var
        DDTLine: Record "DDT Document Line";
        SelectedHeader: Record "DDT Document Header";
        SelectedCount: Integer;
    begin
        SelectedHeader.Copy(DDTHeader);
        SelectedCount := SelectedHeader.Count();
        if SelectedCount = 0 then begin
            Message('Nessun documento selezionato.');
            exit;
        end;
        if not Confirm('Eliminare %1 documento/i DDT selezionato/i e le relative righe?', false, SelectedCount) then
            exit;
        if SelectedHeader.FindSet() then
            repeat
                DDTLine.SetRange("DDT Entry No.", SelectedHeader."Entry No.");
                DDTLine.DeleteAll();
                SelectedHeader.Delete();
            until SelectedHeader.Next() = 0;
        Message('%1 documento/i eliminato/i.', SelectedCount);
    end;

    procedure TestConnection(Setup: Record "DDT OCR Setup"): Text
    var
        HttpClient: HttpClient;
        HttpRequest: HttpRequestMessage;
        HttpResponse: HttpResponseMessage;
        RequestHeaders: HttpHeaders;
        Url: Text;
        BasePath: Text;
        ResponseText: Text;
    begin
        BasePath := GetBasePath(Setup."API Version");
        Url := Setup."Azure DI Endpoint" + BasePath + '?api-version=' + Setup."API Version";

        HttpRequest.Method('GET');
        HttpRequest.SetRequestUri(Url);
        HttpRequest.GetHeaders(RequestHeaders);
        RequestHeaders.Add('Ocp-Apim-Subscription-Key', Setup.GetAPIKey());

        if not HttpClient.Send(HttpRequest, HttpResponse) then
            exit('FAIL: Could not reach endpoint.');

        HttpResponse.Content().ReadAs(ResponseText);
        if HttpResponse.IsSuccessStatusCode() then
            exit('OK: Connection successful.')
        else
            exit('FAIL: ' + Format(HttpResponse.HttpStatusCode()) + ' ' + CopyStr(ResponseText, 1, 200));
    end;


    // =========================================================================
    // HTTP / AZURE SUBMISSION
    // =========================================================================

    local procedure SubmitToAzure(var DDTHeader: Record "DDT Document Header"; var FileInStream: InStream; FileName: Text)
    var
        Setup: Record "DDT OCR Setup";
        HttpClient: HttpClient;
        HttpRequest: HttpRequestMessage;
        HttpResponse: HttpResponseMessage;
        RequestHeaders: HttpHeaders;
        ContentHeaders: HttpHeaders;
        HttpContent: HttpContent;
        Url: Text;
        BasePath: Text;
        ContentType: Text;
        OperationLocation: Text;
        HeaderValues: array[100] of Text;
        FileNameLower: Text;
        OutStr: OutStream;
        TempBlob2: Codeunit "Temp Blob";
        InStr2: InStream;
        ResponseText: Text;
    begin
        Setup := Setup.GetSetup();
        Setup.CheckEnabled();

        BasePath := GetBasePath(Setup."API Version");
        Url := Setup."Azure DI Endpoint" + BasePath + Setup."Model ID" + ':analyze?api-version=' + Setup."API Version";

        FileNameLower := LowerCase(FileName);
        if IsImageExtension(FileNameLower) then
            ContentType := 'image/' + GetImageMimeType(FileNameLower)
        else
            ContentType := 'application/pdf';

        TempBlob2.CreateOutStream(OutStr);
        CopyStream(OutStr, FileInStream);
        TempBlob2.CreateInStream(InStr2);

        HttpContent.WriteFrom(InStr2);
        HttpContent.GetHeaders(ContentHeaders);
        if ContentHeaders.Contains('Content-Type') then
            ContentHeaders.Remove('Content-Type');
        ContentHeaders.Add('Content-Type', ContentType);

        Clear(HttpRequest);
        HttpRequest.Method('POST');
        HttpRequest.SetRequestUri(Url);
        HttpRequest.GetHeaders(RequestHeaders);
        RequestHeaders.Add('Ocp-Apim-Subscription-Key', Setup.GetAPIKey());
        HttpRequest.Content := HttpContent;

        if not HttpClient.Send(HttpRequest, HttpResponse) then begin
            DDTHeader.SetError('HTTP send failed for Azure DI submission.');
            DDTHeader.Modify();
            exit;
        end;

        HttpResponse.Content().ReadAs(ResponseText);

        if HttpResponse.HttpStatusCode() <> 202 then begin
            DDTHeader.SetError('Azure DI submit failed. HTTP ' + Format(HttpResponse.HttpStatusCode()) + ': ' + CopyStr(ResponseText, 1, 250));
            DDTHeader.Modify();
            exit;
        end;

        if not HttpResponse.Headers().GetValues('Operation-Location', HeaderValues) then begin
            DDTHeader.SetError('Azure DI did not return Operation-Location header.');
            DDTHeader.Modify();
            exit;
        end;
        OperationLocation := HeaderValues[1];

        DDTHeader.Status := DDTHeader.Status::Sent;
        DDTHeader.Modify();
        Commit();

        PollAndProcess(DDTHeader, OperationLocation, Setup.GetAPIKey());
    end;

    local procedure PollAndProcess(var DDTHeader: Record "DDT Document Header"; OperationLocation: Text; APIKey: Text)
    var
        HttpClient: HttpClient;
        HttpRequest: HttpRequestMessage;
        HttpResponse: HttpResponseMessage;
        RequestHeaders: HttpHeaders;
        ResponseText: Text;
        JsonObj: JsonObject;
        StatusToken: JsonToken;
        StatusText: Text;
        Attempt: Integer;
        MaxAttempts: Integer;
        Done: Boolean;
    begin
        MaxAttempts := 10;
        Done := false;

        for Attempt := 1 to MaxAttempts do begin
            if not Done then begin
                Sleep(2000);

                Clear(HttpRequest);
                HttpRequest.Method('GET');
                HttpRequest.SetRequestUri(OperationLocation);
                HttpRequest.GetHeaders(RequestHeaders);
                RequestHeaders.Add('Ocp-Apim-Subscription-Key', APIKey);

                if not HttpClient.Send(HttpRequest, HttpResponse) then begin
                    DDTHeader.SetError('Polling HTTP send failed on attempt ' + Format(Attempt));
                    DDTHeader.Modify();
                    Done := true;
                end else begin
                    HttpResponse.Content().ReadAs(ResponseText);

                    if not JsonObj.ReadFrom(ResponseText) then begin
                        DDTHeader.SetError('Invalid JSON in poll response.');
                        DDTHeader.Modify();
                        Done := true;
                    end else begin
                        if JsonObj.Get('status', StatusToken) then
                            StatusText := StatusToken.AsValue().AsText()
                        else
                            StatusText := '';

                        if StatusText = 'succeeded' then begin
                            ParseAzureResponse(DDTHeader, ResponseText);
                            Done := true;
                        end else if StatusText = 'failed' then begin
                            DDTHeader.SetError('Azure DI analysis failed.');
                            DDTHeader.Modify();
                            Done := true;
                        end;
                    end;
                end;
            end;
        end;

        if not Done then begin
            DDTHeader.SetError('Azure DI analysis timed out after ' + Format(MaxAttempts) + ' attempts.');
            DDTHeader.Modify();
        end;
    end;

    // =========================================================================
    // RESPONSE PARSING
    // =========================================================================

    local procedure ParseAzureResponse(var DDTHeader: Record "DDT Document Header"; RawResponseText: Text)
    var
        BlobOutStream: OutStream;
        RootToken: JsonToken;
        RootObj: JsonObject;
        AnalyzeResultObj: JsonObject;
        DocumentsToken: JsonToken;
        DocumentsArr: JsonArray;
        FirstDocToken: JsonToken;
        FirstDocObj: JsonObject;
        FieldsObj: JsonObject;
        ContentToken: JsonToken;
        ContentText: Text;
        DDTLine: Record "DDT Document Line";
        LineNo: Integer;
        StrVal: Text;
    begin
        if not RootToken.ReadFrom(RawResponseText) then begin
            DDTHeader.SetError('Cannot parse Azure response JSON.');
            DDTHeader.Modify();
            exit;
        end;

        // Store raw JSON blob
        DDTHeader.CalcFields("Raw JSON Response");
        DDTHeader."Raw JSON Response".CreateOutStream(BlobOutStream);
        BlobOutStream.WriteText(RawResponseText);
        DDTHeader.Modify();

        if not RootToken.IsObject() then begin
            DDTHeader.SetError('Azure DI response structure non valida.');
            DDTHeader.Modify();
            exit;
        end;

        RootObj := RootToken.AsObject();

        if not GetJsonObject(RootObj, 'analyzeResult', AnalyzeResultObj) then begin
            DDTHeader.SetError('analyzeResult non trovato.');
            DDTHeader.Modify();
            exit;
        end;

        ContentText := '';
        if AnalyzeResultObj.Get('content', ContentToken) then
            if ContentToken.IsValue() then
                ContentText := ContentToken.AsValue().AsText();

        // Try to get structured header fields if documents array exists
        if AnalyzeResultObj.Get('documents', DocumentsToken) and DocumentsToken.IsArray() then begin
            DocumentsArr := DocumentsToken.AsArray();
            if DocumentsArr.Count() > 0 then begin
                DocumentsArr.Get(0, FirstDocToken);
                if FirstDocToken.IsObject() then begin
                    FirstDocObj := FirstDocToken.AsObject();
                    if GetJsonObject(FirstDocObj, 'fields', FieldsObj) then begin
                        StrVal := GetStringField(FieldsObj, 'VendorName');
                        if StrVal = '' then StrVal := GetStringField(FieldsObj, 'vendorName');
                        if StrVal <> '' then
                            DDTHeader."Vendor Name" := CopyStr(StrVal, 1, MaxStrLen(DDTHeader."Vendor Name"));

                        StrVal := GetStringField(FieldsObj, 'VendorTaxId');
                        if StrVal = '' then StrVal := GetStringField(FieldsObj, 'vendorTaxId');
                        if StrVal <> '' then
                            DDTHeader."Vendor VAT Reg. No." := CopyStr(CleanVat(StrVal), 1, MaxStrLen(DDTHeader."Vendor VAT Reg. No."));

                        StrVal := GetStringField(FieldsObj, 'InvoiceId');
                        if StrVal = '' then StrVal := GetStringField(FieldsObj, 'invoiceId');
                        if StrVal <> '' then
                            DDTHeader."DDT Document No." := CopyStr(StrVal, 1, MaxStrLen(DDTHeader."DDT Document No."));

                        StrVal := GetStringField(FieldsObj, 'InvoiceDate');
                        if StrVal = '' then StrVal := GetStringField(FieldsObj, 'invoiceDate');
                        if StrVal = '' then StrVal := GetStringField(FieldsObj, 'DueDate');
                        if StrVal <> '' then
                            DDTHeader."DDT Document Date" := ParseDate(StrVal);
                    end;
                end;
            end;
        end;

        // Always run content fallback to fill any blanks in header
        ParseHeaderFallbackFromContent(DDTHeader, ContentText);
        FindAndSetVendorFromVAT(DDTHeader);
        DDTHeader.Modify();

        // Always use fallback parser for lines — more reliable than structured JSON for DDTs
        DDTLine.SetRange("DDT Entry No.", DDTHeader."Entry No.");
        DDTLine.DeleteAll();
        LineNo := 10000;
        ParseLinesFallback(DDTHeader, DDTLine, RawResponseText, LineNo);

        DDTHeader.Status := DDTHeader.Status::Extracted;
        DDTHeader."Error Message" := '';
        DDTHeader.Modify();
    end;

    // =========================================================================
    // HEADER FALLBACK
    // =========================================================================

    local procedure ParseHeaderFallbackFromContent(var DDTHeader: Record "DDT Document Header"; ContentText: Text)
    var
        Lines: List of [Text];
        TextValue: Text;
        Labels: List of [Text];
    begin
        if ContentText = '' then
            exit;

        Lines := SplitByLF(ContentText);

        if DDTHeader."Vendor VAT Reg. No." = '' then begin
            TextValue := ExtractValueAfterKeywordInLines(Lines, 'P.IVA');
            if TextValue = '' then TextValue := ExtractValueAfterKeywordInLines(Lines, 'P. IVA');
            if TextValue = '' then TextValue := ExtractValueAfterKeywordInLines(Lines, 'PARTITA IVA');
            if TextValue <> '' then
                DDTHeader."Vendor VAT Reg. No." := CopyStr(CleanVat(TextValue), 1, MaxStrLen(DDTHeader."Vendor VAT Reg. No."));
        end;

        if (DDTHeader."Vendor Name" = '') or IsBareLegalFormSuffix(DDTHeader."Vendor Name") then begin
            TextValue := ExtractVendorNameFromLines(Lines);
            if TextValue <> '' then
                DDTHeader."Vendor Name" := CopyStr(TextValue, 1, MaxStrLen(DDTHeader."Vendor Name"));
        end;

        if DDTHeader."DDT Document No." = '' then begin
            ResolveLabels(DDTHeader."Vendor No.", "DDT OCR Field Name"::"Vendor Shipment No.", Labels);
            TextValue := ExtractDocNoFromLines(Lines, Labels);
            if TextValue <> '' then
                DDTHeader."DDT Document No." := CopyStr(TextValue, 1, MaxStrLen(DDTHeader."DDT Document No."));
        end;

        if DDTHeader."DDT Document Date" = 0D then begin
            TextValue := ExtractValueAfterKeywordInLines(Lines, 'DATA');
            if TextValue = '' then TextValue := ExtractValueAfterKeywordInLines(Lines, 'Data documento');
            if TextValue <> '' then
                DDTHeader."DDT Document Date" := ParseDate(TextValue);
        end;
    end;

    // =========================================================================
    // LINE FALLBACK  (REWRITTEN — header-driven, supports any column count/order)
    // =========================================================================

    local procedure ParseLinesFallback(var DDTHeader: Record "DDT Document Header"; var DDTLine: Record "DDT Document Line"; ResponseJson: Text; var LineNo: Integer)
    var
        RootToken: JsonToken;
        RootObj: JsonObject;
        AnalyzeResultObj: JsonObject;
        ContentToken: JsonToken;
        ContentText: Text;
        Lines: List of [Text];
        i: Integer;
        LineText: Text;
        State: Integer; // 0=before header, 1=collecting header cells, 2=in data rows
        ColumnRoles: List of [Text];
        Role: Text;
        LastRole: Text;
        NumColumns: Integer;
        CellBuffer: List of [Text];
        InsertedAny: Boolean;
        UnderscorePos: Integer;
        CurrentCode: Text;
        CurrentDesc: Text;
        CurrentUM: Text;
        CurrentQty: Text;
    begin
        if not RootToken.ReadFrom(ResponseJson) then exit;
        if not RootToken.IsObject then exit;
        RootObj := RootToken.AsObject();
        if not GetJsonObject(RootObj, 'analyzeResult', AnalyzeResultObj) then exit;
        if not AnalyzeResultObj.Get('content', ContentToken) then exit;
        if not ContentToken.IsValue then exit;
        ContentText := ContentToken.AsValue().AsText();
        if ContentText = '' then exit;

        Lines := SplitByLF(ContentText);
        InsertedAny := false;
        State := 0;
        NumColumns := 0;

        for i := 1 to Lines.Count do begin
            Lines.Get(i, LineText);
            LineText := LineText.Trim();
            if LineText = '' then continue;
            case State of
                0:
                    begin
                        Role := ClassifyHeaderCell(LineText);
                        if Role <> '' then begin
                            Clear(ColumnRoles);
                            ColumnRoles.Add(Role);
                            State := 1;
                        end;
                    end;
                1:
                    begin
                        Role := ClassifyHeaderCell(LineText);
                        if Role <> '' then begin
                            // Prevent duplicate UM from "Unità di" + "misura" being two separate lines
                            LastRole := '';
                            if ColumnRoles.Count > 0 then
                                ColumnRoles.Get(ColumnRoles.Count, LastRole);
                            if not ((Role = 'UM') and (LastRole = 'UM')) then
                                ColumnRoles.Add(Role);
                        end else begin
                            if HeaderRolesValid(ColumnRoles) then begin
                                NumColumns := ColumnRoles.Count;
                                if NumColumns <> 4 then
                                    Error('Wrong NumColumns=%1, Roles=%2|%3|%4|%5|%6|%7|%8',
                                        NumColumns,
                                        GetRoleAt(ColumnRoles, 1), GetRoleAt(ColumnRoles, 2),
                                        GetRoleAt(ColumnRoles, 3), GetRoleAt(ColumnRoles, 4),
                                        GetRoleAt(ColumnRoles, 5), GetRoleAt(ColumnRoles, 6),
                                        GetRoleAt(ColumnRoles, 7), GetRoleAt(ColumnRoles, 8));
                                State := 2;
                                Clear(CellBuffer);
                                // Current line is the first data cell of the first row
                                if IsFooterLine(LineText) then break;
                                CellBuffer.Add(LineText);
                                if CellBuffer.Count = NumColumns then begin
                                    EmitDDTLineFromBuffer(DDTHeader, DDTLine, LineNo, CellBuffer, ColumnRoles);
                                    LineNo += 10000;
                                    InsertedAny := true;
                                    Clear(CellBuffer);
                                end;
                            end else begin
                                // Not a real header block — reset and allow this line to start a new one
                                Clear(ColumnRoles);
                                State := 0;
                                Role := ClassifyHeaderCell(LineText);
                                if Role <> '' then begin
                                    ColumnRoles.Add(Role);
                                    State := 1;
                                end;
                            end;
                        end;
                    end;
                2:
                    begin
                        if IsFooterLine(LineText) then break;
                        CellBuffer.Add(LineText);
                        if CellBuffer.Count = NumColumns then begin
                            EmitDDTLineFromBuffer(DDTHeader, DDTLine, LineNo, CellBuffer, ColumnRoles);
                            LineNo += 10000;
                            InsertedAny := true;
                            Clear(CellBuffer);
                        end;
                    end;
            end;
        end;

        if InsertedAny then begin

            exit;
        end;
        // Second pass: legacy underscore-separated lines
        CurrentCode := '';
        CurrentDesc := '';
        CurrentUM := '';
        CurrentQty := '';
        for i := 1 to Lines.Count do begin
            Lines.Get(i, LineText);
            LineText := LineText.Trim();
            if LineText = '' then continue;
            if IsFooterLine(LineText) then break;
            UnderscorePos := StrPos(LineText, '_');
            if UnderscorePos > 1 then begin
                CurrentCode := LineText.Substring(1, UnderscorePos - 1).Trim();
                CurrentDesc := DelChr(LineText.Substring(UnderscorePos + 1), '=', ' ').Trim();
                CurrentQty := '';
                CurrentUM := '';
                if i + 1 <= Lines.Count then begin
                    Lines.Get(i + 1, CurrentQty);
                    CurrentQty := CurrentQty.Trim();
                end;
                if i + 2 <= Lines.Count then begin
                    Lines.Get(i + 2, CurrentUM);
                    CurrentUM := CurrentUM.Trim();
                end;
                if (CurrentCode <> '') or (CurrentDesc <> '') then begin
                    InsertDDTLine(DDTHeader, DDTLine, LineNo, CurrentCode, CurrentDesc, CurrentUM, CurrentQty);
                    LineNo += 10000;
                end;
            end;
        end;
    end;

    local procedure ClassifyHeaderCell(LineText: Text): Text
    var
        Upper: Text;
    begin
        Upper := UpperCase(LineText.Trim());

        // CODE column — only short standalone tokens, NOT full sentences
        if Upper = 'NR.' then exit('CODE');
        if Upper = 'NR' then exit('CODE');
        if Upper = 'N.' then exit('CODE');
        if Upper = 'N°' then exit('CODE');
        if Upper = 'COD. ART.' then exit('CODE');
        if Upper = 'COD.ART.' then exit('CODE');
        if Upper = 'COD. ART' then exit('CODE');
        if Upper = 'CODICE ARTICOLO' then exit('CODE');
        if Upper = 'CODICE' then exit('CODE');
        if Upper = 'COD.' then exit('CODE');
        if Upper = 'COD' then exit('CODE');
        if Upper = 'ARTICOLO' then exit('CODE');

        // DESCRIPTION column
        if Upper = 'DESCRIZIONE' then exit('DESC');

        // QUANTITY column
        if StrPos(Upper, 'QUANT') <> 0 then exit('QTY');

        // UNIT OF MEASURE column
        if Upper = 'U.M.' then exit('UM');
        if Upper = 'UM' then exit('UM');
        if Upper = 'U.M' then exit('UM');
        if Upper = 'U. M.' then exit('UM');
        if StrPos(Upper, 'UNIT') <> 0 then exit('UM');
        if StrPos(Upper, 'MISURA') <> 0 then exit('UM');

        // SKIP columns
        if StrPos(Upper, 'PREZZO') <> 0 then exit('SKIP');
        if StrPos(Upper, 'COD. IVA') <> 0 then exit('SKIP');
        if StrPos(Upper, 'COD.IVA') <> 0 then exit('SKIP');
        if Upper = 'IVA' then exit('SKIP');
        if StrPos(Upper, 'ALIQUOTA') <> 0 then exit('SKIP');
        if StrPos(Upper, 'IMPORTO') <> 0 then exit('SKIP');
        if StrPos(Upper, 'SCONTO') <> 0 then exit('SKIP');
        if StrPos(Upper, 'TOTALE') <> 0 then exit('SKIP');
        if StrPos(Upper, 'VALORE') <> 0 then exit('SKIP');

        exit('');
    end;

    local procedure HeaderRolesValid(ColumnRoles: List of [Text]): Boolean
    var
        j: Integer;
        Role: Text;
        HasDesc: Boolean;
        HasCodeOrQty: Boolean;
    begin
        if ColumnRoles.Count() < 3 then exit(false);
        for j := 1 to ColumnRoles.Count() do begin
            ColumnRoles.Get(j, Role);
            if Role = 'DESC' then HasDesc := true;
            if (Role = 'CODE') or (Role = 'QTY') then HasCodeOrQty := true;
        end;
        exit(HasDesc and HasCodeOrQty);
    end;
    #region GetRoleAt
    local procedure GetRoleAt(Roles: List of [Text]; Idx: Integer): Text
    var
        R: Text;
    begin
        if Idx <= Roles.Count then
            Roles.Get(Idx, R);
        exit(R);
    end;
    #endregion

    local procedure EmitDDTLineFromBuffer(var DDTHeader: Record "DDT Document Header"; var DDTLine: Record "DDT Document Line"; LineNo: Integer; CellBuffer: List of [Text]; ColumnRoles: List of [Text])
    var
        j: Integer;
        Role: Text;
        Cell: Text;
        CodeTxt: Text;
        DescTxt: Text;
        UMTxt: Text;
        QtyTxt: Text;
    begin
        for j := 1 to CellBuffer.Count() do begin
            ColumnRoles.Get(j, Role);
            CellBuffer.Get(j, Cell);
            case Role of
                'CODE':
                    CodeTxt := Cell;
                'DESC':
                    DescTxt := Cell;
                'UM':
                    UMTxt := Cell;
                'QTY':
                    QtyTxt := Cell;
            end;
        end;
        InsertDDTLine(DDTHeader, DDTLine, LineNo, CodeTxt, DescTxt, UMTxt, QtyTxt);
    end;

    local procedure InsertDDTLine(var DDTHeader: Record "DDT Document Header"; var DDTLine: Record "DDT Document Line"; LineNo: Integer; CodeTxt: Text; DescrTxt: Text; UMTxt: Text; QtyTxt: Text)
    begin
        if (CodeTxt.Trim() = '') and (DescrTxt.Trim() = '') then exit;
        DDTLine.Init();
        DDTLine."DDT Entry No." := DDTHeader."Entry No.";
        DDTLine."Line No." := LineNo;
        DDTLine."Supplier Item No." := CopyStr(CodeTxt.Trim(), 1, MaxStrLen(DDTLine."Supplier Item No."));
        DDTLine.Description := CopyStr(DescrTxt.Trim(), 1, MaxStrLen(DDTLine.Description));
        DDTLine."Unit of Measure" := CopyStr(UMTxt.Trim(), 1, MaxStrLen(DDTLine."Unit of Measure"));
        DDTLine.Quantity := ParseDecimal(QtyTxt);
        DDTLine.Insert();
    end;

    local procedure IsFooterLine(Line: Text): Boolean
    var
        ULine: Text;
    begin
        ULine := UpperCase(Line);
        exit(
            (StrPos(ULine, 'VETTORE') > 0) or (StrPos(ULine, 'INIZIO TRASPORTO') > 0) or
            (StrPos(ULine, 'PAGARE A') > 0) or (StrPos(ULine, 'NR. COLLI') > 0) or
            (StrPos(ULine, 'TRASPORTATORE') > 0) or (StrPos(ULine, 'FIRMA') > 0) or
            (StrPos(ULine, 'DESTINATARIO') > 0) or (StrPos(ULine, 'TOTALE') > 0) or
            (StrPos(ULine, 'IMPONIBILE') > 0) or (StrPos(ULine, 'IMPOSTA') > 0)
        );
    end;

    // =========================================================================
    // DOCUMENT NUMBER EXTRACTION  (REWRITTEN — prepends N. Documento / Numero documento)
    // =========================================================================

    local procedure ExtractDocNoFromLines(Lines: List of [Text]; Labels: List of [Text]): Text
    var
        i: Integer;
        j: Integer;
        LineText: Text;
        LabelText: Text;
        Candidate: Text;
        FallbackLabels: List of [Text];
        PriorityLabels: List of [Text];
    begin
        // Priority pass: brand-new keywords requested for the failing PDFs,
        // tried BEFORE anything coming from mapping.
        PriorityLabels.Add('N. Documento');
        PriorityLabels.Add('Numero documento');

        for i := 1 to PriorityLabels.Count() do begin
            PriorityLabels.Get(i, LabelText);
            for j := 1 to Lines.Count() do begin
                Lines.Get(j, LineText);
                if LineContainsLabel(LineText, LabelText) and
                   (not HasDisqualifyingContext(LineText)) and
                   (not IsBodyTableContext(Lines, j)) then begin
                    Candidate := NormalizeDocumentNoCandidate(ExtractAfterLabel(LineText, LabelText));
                    if IsStrongDocumentNo(Candidate) then exit(Candidate);
                    if ScanForwardForDocumentNo(Lines, j + 1, 8, Candidate) then exit(Candidate);
                end;
            end;
        end;

        // Original mapping-driven labels
        SortLabelsLongestFirst(Labels);

        for i := 1 to Labels.Count() do begin
            Labels.Get(i, LabelText);
            for j := 1 to Lines.Count() do begin
                Lines.Get(j, LineText);
                if LineContainsLabel(LineText, LabelText) and
                   (not HasDisqualifyingContext(LineText)) and
                   (not IsBodyTableContext(Lines, j)) then begin
                    Candidate := NormalizeDocumentNoCandidate(ExtractAfterLabel(LineText, LabelText));
                    if IsStrongDocumentNo(Candidate) then exit(Candidate);
                    if ScanForwardForDocumentNo(Lines, j + 1, 8, Candidate) then exit(Candidate);
                end;
            end;
        end;

        GetDocNoFallbackLabels(Labels, FallbackLabels);
        SortLabelsLongestFirst(FallbackLabels);

        for i := 1 to FallbackLabels.Count() do begin
            FallbackLabels.Get(i, LabelText);
            for j := 1 to Lines.Count() do begin
                Lines.Get(j, LineText);
                if LineContainsLabel(LineText, LabelText) and
                   (not HasDisqualifyingContext(LineText)) and
                   (not IsBodyTableContext(Lines, j)) then begin
                    Candidate := NormalizeDocumentNoCandidate(ExtractAfterLabel(LineText, LabelText));
                    if IsStrongDocumentNo(Candidate) then exit(Candidate);
                    if ScanForwardForDocumentNo(Lines, j + 1, 8, Candidate) then exit(Candidate);
                end;
            end;
        end;

        exit('');
    end;

    local procedure ScanForwardForDocumentNo(OCRLines: List of [Text]; StartIdx: Integer; MaxLines: Integer; var Found: Text): Boolean
    var
        i: Integer;
        LineText: Text;
        NextLineText: Text;
        Candidate: Text;
        Limit: Integer;
        PureDigitBeforeDate: Text;
    begin
        Limit := StartIdx + MaxLines - 1;
        if Limit > OCRLines.Count() then Limit := OCRLines.Count();
        PureDigitBeforeDate := '';

        for i := StartIdx to Limit do begin
            OCRLines.Get(i, LineText);
            LineText := LineText.Trim();
            if LineText = '' then continue;
            if IsKnownLabel(LineText) then continue;
            if IsPageHeader(LineText) then continue;

            Candidate := NormalizeDocumentNoCandidate(LineText);
            if IsLikelyDateCandidate(Candidate) then continue;
            if IsLikelyVatNumber(Candidate) then continue;

            if IsPureDigits(Candidate) then begin
                if (PureDigitBeforeDate = '') and (i + 1 <= OCRLines.Count()) then begin
                    OCRLines.Get(i + 1, NextLineText);
                    if IsLikelyDateCandidate(NextLineText.Trim()) then
                        PureDigitBeforeDate := Candidate;
                end;
                continue;
            end;

            if IsStrongDocumentNo(Candidate) then begin
                Found := Candidate;
                exit(true);
            end;
        end;

        if PureDigitBeforeDate <> '' then begin
            Found := PureDigitBeforeDate;
            exit(true);
        end;

        Found := '';
        exit(false);
    end;

    local procedure GetDocNoFallbackLabels(AlreadyTried: List of [Text]; var FallbackLabels: List of [Text])
    var
        Mapping: Record "DDT OCR Field Mapping";
        MappingDefaults: Codeunit "DDT OCR Mapping Defaults";
        LabelText: Text;
    begin
        MappingDefaults.InsertGlobalDefaults();
        Mapping.SetRange("Vendor No.", '*');
        Mapping.SetRange("Document Type", Mapping."Document Type"::DDT);
        Mapping.SetRange("Field Name", Mapping."Field Name"::"Vendor Shipment No.");
        Mapping.SetRange(Enabled, true);
        if Mapping.FindSet() then
            repeat
                LabelText := Mapping."OCR Name";
                if not AlreadyTried.Contains(LabelText) then
                    if not FallbackLabels.Contains(LabelText) then
                        FallbackLabels.Add(LabelText);
            until Mapping.Next() = 0;
    end;

    // =========================================================================
    // LABEL / VENDOR RESOLUTION
    // =========================================================================

    local procedure ResolveLabels(VendorNo: Code[20]; FieldName: Enum "DDT OCR Field Name"; var Labels: List of [Text])
    var
        Mapping: Record "DDT OCR Field Mapping";
        MappingDefaults: Codeunit "DDT OCR Mapping Defaults";
        TempLabels: List of [Text];
    begin
        Mapping.GetOCRNames(VendorNo, Mapping."Document Type"::DDT, FieldName, TempLabels);
        if TempLabels.Count() = 0 then begin
            MappingDefaults.InsertGlobalDefaults();
            Mapping.GetOCRNames(VendorNo, Mapping."Document Type"::DDT, FieldName, TempLabels);
        end;
        Labels := TempLabels;
    end;

    local procedure FindAndSetVendorFromVAT(var DDTHeader: Record "DDT Document Header")
    var
        Vendor: Record Vendor;
        CleanVATNo: Text;
    begin
        CleanVATNo := CleanVat(DDTHeader."Vendor VAT Reg. No.");
        if CleanVATNo = '' then exit;

        Vendor.Reset();
        Vendor.SetRange("VAT Registration No.", CleanVATNo);
        if not Vendor.FindFirst() then begin
            Vendor.Reset();
            Vendor.SetRange("VAT Registration No.", DDTHeader."Vendor VAT Reg. No.");
            if not Vendor.FindFirst() then exit;
        end;

        DDTHeader."Vendor No." := Vendor."No.";
        if DDTHeader."Vendor Name" = '' then
            DDTHeader."Vendor Name" := CopyStr(Vendor.Name, 1, MaxStrLen(DDTHeader."Vendor Name"));
    end;

    // =========================================================================
    // JSON HELPERS
    // =========================================================================

    local procedure GetJsonObject(Parent: JsonObject; KeyName: Text; var Result: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        if not Parent.Get(KeyName, Token) then exit(false);
        if not Token.IsObject() then exit(false);
        Result := Token.AsObject();
        exit(true);
    end;

    local procedure ExtractJsonArray(Token: JsonToken; var ResultArr: JsonArray): Boolean
    var
        WrapObj: JsonObject;
        InnerToken: JsonToken;
        FieldName: Text;
        Names: List of [Text];
    begin
        if Token.IsArray() then begin
            ResultArr := Token.AsArray();
            exit(true);
        end;
        if not Token.IsObject() then exit(false);

        WrapObj := Token.AsObject();
        Names.Add('valueArray');
        Names.Add('value');
        Names.Add('values');
        Names.Add('items');
        Names.Add('content');

        foreach FieldName in Names do
            if WrapObj.Get(FieldName, InnerToken) then
                if InnerToken.IsArray() then begin
                    ResultArr := InnerToken.AsArray();
                    exit(true);
                end;

        exit(false);
    end;

    local procedure GetStringField(FieldsObj: JsonObject; FieldName: Text): Text
    var
        Token: JsonToken;
        InnerToken: JsonToken;
        ValObj: JsonObject;
    begin
        if not FieldsObj.Get(FieldName, Token) then exit('');
        if Token.IsValue() then exit(Token.AsValue().AsText());
        if not Token.IsObject() then exit('');

        ValObj := Token.AsObject();
        if ValObj.Get('valueString', InnerToken) then if InnerToken.IsValue() then exit(InnerToken.AsValue().AsText());
        if ValObj.Get('valueDate', InnerToken) then if InnerToken.IsValue() then exit(InnerToken.AsValue().AsText());
        if ValObj.Get('valueNumber', InnerToken) then if InnerToken.IsValue() then exit(InnerToken.AsValue().AsText());
        if ValObj.Get('content', InnerToken) then if InnerToken.IsValue() then exit(InnerToken.AsValue().AsText());
        exit('');
    end;

    // =========================================================================
    // OCR TEXT HELPERS
    // =========================================================================

    local procedure ExtractValueAfterKeywordInLines(Lines: List of [Text]; Keyword: Text): Text
    var
        i: Integer;
        TrimmedLine: Text;
        NextLine: Text;
        PosColon: Integer;
    begin
        for i := 1 to Lines.Count() do begin
            Lines.Get(i, TrimmedLine);
            TrimmedLine := TrimmedLine.Trim();
            if TrimmedLine = '' then continue;
            if ContainsTextCI(TrimmedLine, Keyword) then begin
                PosColon := StrPos(TrimmedLine, ':');
                if PosColon > 0 then exit(TrimmedLine.Substring(PosColon + 1).Trim());
                if i + 1 <= Lines.Count() then begin
                    Lines.Get(i + 1, NextLine);
                    if NextLine.Trim() <> '' then exit(NextLine.Trim());
                end;
                if i + 2 <= Lines.Count() then begin
                    Lines.Get(i + 2, NextLine);
                    if NextLine.Trim() <> '' then exit(NextLine.Trim());
                end;
            end;
        end;
        exit('');
    end;

    local procedure ExtractVendorNameFromLines(Lines: List of [Text]): Text
    var
        i: Integer;
        k: Integer;
        LineText: Text;
        Neighbor: Text;
        SuffixOnLine: Text;
        ContainsSuffix: Boolean;
    begin
        for i := 1 to Lines.Count() do begin
            Lines.Get(i, LineText);
            LineText := LineText.Trim();
            if LineText = '' then continue;

            ContainsSuffix :=
                ContainsTextCI(LineText, 'S.R.L') or ContainsTextCI(LineText, 'SRL') or
                ContainsTextCI(LineText, 'S.P.A') or ContainsTextCI(LineText, 'SPA') or
                ContainsTextCI(LineText, 'S.N.C') or ContainsTextCI(LineText, 'SNC') or
                ContainsTextCI(LineText, 'S.A.S') or ContainsTextCI(LineText, 'SAS');

            if not ContainsSuffix then continue;

            // CASE A: line is exactly a bare suffix ("S.r.l.") — combine with previous non-empty line
            if IsBareLegalFormSuffix(LineText) then begin
                for k := i - 1 downto 1 do begin
                    Lines.Get(k, Neighbor);
                    Neighbor := Neighbor.Trim();
                    if Neighbor <> '' then
                        exit(Neighbor + ' ' + LineText);
                end;
                exit(LineText);
            end;

            // CASE B: line STARTS with a legal-form suffix followed by junk
            // (e.g. "S.r.l. - DEDOCUMENTO DI TRASPORTO")
            // Extract just the suffix and combine with previous non-empty line.
            SuffixOnLine := ExtractLeadingLegalForm(LineText);
            if SuffixOnLine <> '' then begin
                for k := i - 1 downto 1 do begin
                    Lines.Get(k, Neighbor);
                    Neighbor := Neighbor.Trim();
                    if Neighbor <> '' then
                        exit(Neighbor + ' ' + SuffixOnLine);
                end;
                exit(SuffixOnLine);
            end;

            // CASE C: full vendor line on a single row — return as-is
            exit(LineText);
        end;
        exit('');
    end;

    local procedure ExtractLeadingLegalForm(LineText: Text): Text
    var
        Trimmed: Text;
        Upper: Text;
        Forms: List of [Text];
        FormText: Text;
        Pos: Integer;
        EndPos: Integer;
    begin
        Trimmed := LineText.Trim();
        Upper := UpperCase(Trimmed);

        Forms.Add('S.R.L.');
        Forms.Add('S.R.L');
        Forms.Add('SRL');
        Forms.Add('S.P.A.');
        Forms.Add('S.P.A');
        Forms.Add('SPA');
        Forms.Add('S.N.C.');
        Forms.Add('S.N.C');
        Forms.Add('SNC');
        Forms.Add('S.A.S.');
        Forms.Add('S.A.S');
        Forms.Add('SAS');

        foreach FormText in Forms do begin
            Pos := StrPos(Upper, FormText);
            // Must appear at the start (allowing only whitespace before)
            if (Pos = 1) then begin
                EndPos := StrLen(FormText);
                exit(CopyStr(Trimmed, 1, EndPos));
            end;
        end;
        exit('');
    end;

    local procedure IsBareLegalFormSuffix(InputText: Text): Boolean
    var
        Compact: Text;
    begin
        Compact := UpperCase(InputText.Trim());
        Compact := Compact.Replace('.', '').Replace(' ', '').Replace(',', '');
        exit((Compact = 'SRL') or (Compact = 'SPA') or (Compact = 'SNC') or (Compact = 'SAS') or
             (Compact = 'SRLS') or (Compact = 'SAPA'));
    end;


    local procedure LineContainsLabel(LineText: Text; LabelText: Text): Boolean
    var
        UpperLine: Text;
        UpperLabel: Text;
        Pos: Integer;
        CharBefore: Char;
        CharAfter: Char;
        NormLine: Text;
        NormLabel: Text;
    begin
        if (LineText = '') or (LabelText = '') then exit(false);
        UpperLine := UpperCase(LineText);
        UpperLabel := UpperCase(LabelText);
        Pos := StrPos(UpperLine, UpperLabel);
        if Pos > 0 then begin
            if Pos > 1 then CharBefore := UpperLine[Pos - 1] else CharBefore := ' ';
            if Pos + StrLen(UpperLabel) <= StrLen(UpperLine) then
                CharAfter := UpperLine[Pos + StrLen(UpperLabel)]
            else
                CharAfter := ' ';
            if (not IsAlphaNum(CharBefore)) and (not IsAlphaNum(CharAfter)) then exit(true);
        end;
        NormLine := NormalizeText(UpperLine);
        NormLabel := NormalizeText(UpperLabel);
        if NormLabel = '' then exit(false);
        exit(StrPos(NormLine, NormLabel) > 0);
    end;

    local procedure ExtractAfterLabel(LineText: Text; LabelText: Text): Text
    var
        UpperLine: Text;
        UpperLabel: Text;
        Pos: Integer;
        Remainder: Text;
        NormLine: Text;
        NormLabel: Text;
        NormPos: Integer;
    begin
        if (LineText = '') or (LabelText = '') then exit('');
        UpperLine := UpperCase(LineText);
        UpperLabel := UpperCase(LabelText);
        Pos := StrPos(UpperLine, UpperLabel);
        if Pos > 0 then begin
            Remainder := CopyStr(LineText, Pos + StrLen(LabelText));
            exit(TrimLeadingSeparators(Remainder));
        end;
        NormLine := NormalizeText(UpperLine);
        NormLabel := NormalizeText(UpperLabel);
        if NormLabel = '' then exit('');
        NormPos := StrPos(NormLine, NormLabel);
        if NormPos > 0 then begin
            Remainder := CopyStr(LineText, NormPos + StrLen(LabelText));
            exit(TrimLeadingSeparators(Remainder));
        end;
        exit('');
    end;

    local procedure HasDisqualifyingContext(LineText: Text): Boolean
    var
        Upper: Text;
    begin
        Upper := UpperCase(LineText.Trim());
        exit(
            (StrPos(Upper, 'CLIENTE') > 0) or (StrPos(Upper, 'PAGARE') > 0) or
            (StrPos(Upper, 'NR. FOR.') > 0) or (StrPos(Upper, 'CONTO') > 0)
        );
    end;

    local procedure IsBodyTableContext(OCRLines: List of [Text]; LabelLineIdx: Integer): Boolean
    var
        i: Integer;
        LineText: Text;
        Upper: Text;
        Limit: Integer;
    begin
        Limit := LabelLineIdx + 3;
        if Limit > OCRLines.Count() then Limit := OCRLines.Count();
        for i := LabelLineIdx + 1 to Limit do begin
            OCRLines.Get(i, LineText);
            Upper := UpperCase(LineText.Trim());
            if (StrPos(Upper, 'DESCRIZIONE') > 0) or (StrPos(Upper, 'U.M.') > 0) or
               (StrPos(Upper, 'QUANTIT') > 0) or (StrPos(Upper, 'PREZZO') > 0) or
               (StrPos(Upper, 'IMPORTO') > 0) then
                exit(true);
        end;
        exit(false);
    end;

    local procedure IsKnownLabel(LineText: Text): Boolean
    var
        Upper: Text;
    begin
        Upper := UpperCase(LineText.Trim());
        if StrPos(Upper, 'NR. RICEVUTA') <> 0 then exit(true);
        if StrPos(Upper, 'NR. DDT') <> 0 then exit(true);
        if StrPos(Upper, 'NUMERO DDT') <> 0 then exit(true);
        if StrPos(Upper, 'NUMERO DOCUMENTO') <> 0 then exit(true);
        if StrPos(Upper, 'N. DOCUMENTO') <> 0 then exit(true);
        if StrPos(Upper, 'DATA DOCUMENTO') <> 0 then exit(true);
        if StrPos(Upper, 'DATA TRASPORTO') <> 0 then exit(true);
        if StrPos(Upper, 'PARTITA IVA') <> 0 then exit(true);
        if StrPos(Upper, 'P. IVA') <> 0 then exit(true);
        if StrPos(Upper, 'P.IVA') <> 0 then exit(true);
        if StrPos(Upper, 'CODICE FISCALE') <> 0 then exit(true);
        if StrPos(Upper, 'DESCRIZIONE') <> 0 then exit(true);
        if StrPos(Upper, 'QUANTIT') <> 0 then exit(true);
        if (StrPos(Upper, 'UNIT') <> 0) and (StrPos(Upper, 'MISURA') <> 0) then exit(true);
        if Upper = 'U.M.' then exit(true);
        if Upper = 'UM' then exit(true);
        if StrPos(Upper, 'COD. ART.') <> 0 then exit(true);
        if StrPos(Upper, 'IMPORTO') <> 0 then exit(true);
        if StrPos(Upper, 'TELEFONO') <> 0 then exit(true);
        if StrPos(Upper, 'IBAN') <> 0 then exit(true);
        if StrPos(Upper, 'FIRMA') <> 0 then exit(true);
        if StrPos(Upper, 'CAUSALE') <> 0 then exit(true);
        if StrPos(Upper, 'PORTO') <> 0 then exit(true);
        if StrPos(Upper, 'INDIRIZZO') <> 0 then exit(true);
        if Upper = 'NR.' then exit(true);
        exit(false);
    end;

    local procedure IsPageHeader(LineText: Text): Boolean
    var
        Upper: Text;
    begin
        Upper := UpperCase(LineText.Trim());
        exit(
            (StrPos(Upper, 'PAGINA') > 0) or (StrPos(Upper, 'RICEZIONE') > 0) or
            (StrPos(Upper, 'ACQUISTI') > 0) or
            ((StrPos(Upper, 'DOCUMENTO') > 0) and (StrPos(Upper, 'TRASPORTO') > 0))
        );
    end;

    // =========================================================================
    // STRING / CHAR HELPERS
    // =========================================================================

    local procedure SplitByLF(Content: Text): List of [Text]
    begin
        exit(Content.Split(GetLF()));
    end;

    local procedure GetLF(): Text
    var
        LFChar: Char;
    begin
        LFChar := 10;
        exit(Format(LFChar));
    end;

    local procedure GetBasePath(APIVersion: Text): Text
    begin
        if APIVersion >= '2024-11-30' then
            exit('documentintelligence/documentModels/')
        else
            exit('formrecognizer/documentModels/');
    end;

    local procedure IsImageExtension(FileNameLower: Text): Boolean
    begin
        exit(
            (StrPos(FileNameLower, '.jpg') > 0) or (StrPos(FileNameLower, '.jpeg') > 0) or
            (StrPos(FileNameLower, '.png') > 0) or (StrPos(FileNameLower, '.tiff') > 0) or
            (StrPos(FileNameLower, '.bmp') > 0)
        );
    end;

    local procedure GetImageMimeType(FileNameLower: Text): Text
    begin
        if StrPos(FileNameLower, '.png') > 0 then exit('png');
        if StrPos(FileNameLower, '.tiff') > 0 then exit('tiff');
        if StrPos(FileNameLower, '.bmp') > 0 then exit('bmp');
        exit('jpeg');
    end;

    local procedure CleanVat(VatText: Text): Text
    var
        Upper: Text;
        Result: Text;
        i: Integer;
        C: Char;
    begin
        Upper := UpperCase(VatText.Trim());
        if CopyStr(Upper, 1, 2) = 'IT' then Upper := CopyStr(Upper, 3);
        Result := '';
        for i := 1 to StrLen(Upper) do begin
            C := Upper[i];
            if (C >= 48) and (C <= 57) then Result += Format(C);
        end;
        exit(Result);
    end;

    local procedure ParseDate(DateText: Text): Date
    var
        CleanedText: Text;
        DateValue: Date;
        Parts: List of [Text];
        Day: Integer;
        Month: Integer;
        Year: Integer;
        Part1: Text;
        Part2: Text;
        Part3: Text;
    begin
        CleanedText := DateText.Trim();
        if CleanedText = '' then exit(0D);
        if Evaluate(DateValue, CleanedText) then exit(DateValue);

        Parts := CleanedText.Split(' ');
        if Parts.Count() = 3 then begin
            Parts.Get(1, Part1);
            Parts.Get(2, Part2);
            Parts.Get(3, Part3);
            if Evaluate(Day, Part1.Trim()) then begin
                Month := ItalianMonthToInt(Part2.Trim());
                if Month > 0 then
                    if Evaluate(Year, Part3.Trim()) then begin
                        if Year < 100 then Year += 2000;
                        if (Day >= 1) and (Day <= 31) and (Year >= 1900) then
                            exit(DMY2Date(Day, Month, Year));
                    end;
            end;
        end;

        CleanedText := CleanedText.Replace('-', '/').Replace('.', '/');
        Parts := CleanedText.Split('/');
        if Parts.Count() >= 3 then begin
            Parts.Get(1, Part1);
            Parts.Get(2, Part2);
            Parts.Get(3, Part3);
            if not Evaluate(Day, Part1.Trim()) then exit(0D);
            if not Evaluate(Month, Part2.Trim()) then begin
                Month := ItalianMonthToInt(Part2.Trim());
                if Month = 0 then exit(0D);
            end;
            if not Evaluate(Year, Part3.Trim()) then exit(0D);
            if Year < 100 then Year += 2000;
            if (Day >= 1) and (Day <= 31) and (Month >= 1) and (Month <= 12) and (Year >= 1900) then
                exit(DMY2Date(Day, Month, Year));
        end;
        exit(0D);
    end;

    local procedure ItalianMonthToInt(MonthText: Text): Integer
    var
        Upper: Text;
    begin
        Upper := UpperCase(MonthText.Trim());
        case Upper of
            'GENNAIO':
                exit(1);
            'FEBBRAIO':
                exit(2);
            'MARZO':
                exit(3);
            'APRILE':
                exit(4);
            'MAGGIO':
                exit(5);
            'GIUGNO':
                exit(6);
            'LUGLIO':
                exit(7);
            'AGOSTO':
                exit(8);
            'SETTEMBRE':
                exit(9);
            'OTTOBRE':
                exit(10);
            'NOVEMBRE':
                exit(11);
            'DICEMBRE':
                exit(12);
        end;
        exit(0);
    end;

    local procedure ParseDecimal(DecText: Text): Decimal
    var
        Result: Decimal;
        Clean: Text;
    begin
        Clean := DecText.Trim().Replace(' ', '').Replace('€', '').Replace('.', '').Replace(',', '.');
        if Evaluate(Result, Clean) then exit(Result);
        exit(0);
    end;

    local procedure ContainsTextCI(InputText: Text; SearchText: Text): Boolean
    begin
        exit(StrPos(UpperCase(InputText), UpperCase(SearchText)) > 0);
    end;

    local procedure NormalizeDocumentNoCandidate(Candidate: Text): Text
    var
        Cleaned: Text;
        Result: Text;
        i: Integer;
        C: Char;
    begin
        Cleaned := Candidate.Trim();
        if Cleaned = '' then exit('');

        while StrLen(Cleaned) > 0 do begin
            C := Cleaned[1];
            if IsSeparatorChar(C) then Cleaned := CopyStr(Cleaned, 2) else break;
        end;

        Cleaned := CollapseSpacesAroundSeparators(Cleaned);
        Result := '';
        for i := 1 to StrLen(Cleaned) do begin
            C := Cleaned[i];
            if ((C >= 48) and (C <= 57)) or ((C >= 65) and (C <= 90)) or
               ((C >= 97) and (C <= 122)) or (C = 47) or (C = 45) then
                Result += Format(C)
            else
                break;
        end;
        exit(Result);
    end;

    local procedure CollapseSpacesAroundSeparators(InputText: Text): Text
    var
        Result: Text;
        i: Integer;
        C: Char;
        Prev: Char;
        Next: Char;
    begin
        Result := '';
        for i := 1 to StrLen(InputText) do begin
            C := InputText[i];
            if C = 32 then begin
                if StrLen(Result) > 0 then begin
                    Prev := Result[StrLen(Result)];
                    if (Prev = 47) or (Prev = 45) then continue;
                end;
                if i < StrLen(InputText) then begin
                    Next := InputText[i + 1];
                    if (Next = 47) or (Next = 45) then continue;
                end;
            end;
            Result += Format(C);
        end;
        exit(Result);
    end;

    local procedure IsStrongDocumentNo(Candidate: Text): Boolean
    begin
        exit(IsYearSlashNumber(Candidate) or IsAlphaNumericDocNo(Candidate));
    end;

    local procedure IsYearSlashNumber(ValueText: Text): Boolean
    var
        Normalized: Text;
        Parts: List of [Text];
        Part1: Text;
        Part2: Text;
        Y: Integer;
        N: Integer;
    begin
        Normalized := CollapseSpacesAroundSeparators(ValueText.Trim());
        if StrPos(Normalized, '/') = 0 then exit(false);
        Parts := Normalized.Split('/');
        if Parts.Count() <> 2 then exit(false);
        Parts.Get(1, Part1);
        Parts.Get(2, Part2);
        if not Evaluate(Y, Part1.Trim()) then exit(false);
        if not Evaluate(N, Part2.Trim()) then exit(false);
        exit((Y >= 2000) and (Y <= 2100) and (N > 0));
    end;

    local procedure IsAlphaNumericDocNo(Candidate: Text): Boolean
    var
        Trimmed: Text;
        i: Integer;
        C: Char;
        HasLetter: Boolean;
        HasDigitLocal: Boolean;
    begin
        Trimmed := Candidate.Trim();
        if StrLen(Trimmed) < 3 then exit(false);
        for i := 1 to StrLen(Trimmed) do begin
            C := Trimmed[i];
            if ((C >= 65) and (C <= 90)) or ((C >= 97) and (C <= 122)) then
                HasLetter := true
            else if (C >= 48) and (C <= 57) then
                HasDigitLocal := true
            else if not ((C = 47) or (C = 45)) then exit(false);
        end;
        exit(HasLetter and HasDigitLocal);
    end;

    local procedure IsPureDigits(InputText: Text): Boolean
    var
        i: Integer;
        C: Char;
        Trimmed: Text;
    begin
        Trimmed := InputText.Trim();
        if Trimmed = '' then exit(false);
        for i := 1 to StrLen(Trimmed) do begin
            C := Trimmed[i];
            if not ((C >= 48) and (C <= 57)) then exit(false);
        end;
        exit(true);
    end;

    local procedure IsLikelyVatNumber(Candidate: Text): Boolean
    var
        Upper: Text;
        Cleaned: Text;
    begin
        Upper := UpperCase(Candidate.Trim());
        if CopyStr(Upper, 1, 2) = 'IT' then
            Cleaned := CleanVat(CopyStr(Upper, 3))
        else
            Cleaned := CleanVat(Upper);
        if StrLen(Cleaned) = 11 then exit(true);
        if (StrLen(Cleaned) >= 11) and (StrLen(Cleaned) <= 13) and (CopyStr(Upper, 1, 2) = 'IT') then exit(true);
        exit(false);
    end;

    local procedure IsLikelyDateCandidate(Candidate: Text): Boolean
    var
        Trimmed: Text;
        Upper: Text;
        Parts: List of [Text];
        Normalized: Text;
    begin
        Trimmed := Candidate.Trim();
        if Trimmed = '' then exit(false);
        Upper := UpperCase(Trimmed);
        if (StrPos(Upper, 'GENNAIO') > 0) or (StrPos(Upper, 'FEBBRAIO') > 0) or
           (StrPos(Upper, 'MARZO') > 0) or (StrPos(Upper, 'APRILE') > 0) or
           (StrPos(Upper, 'MAGGIO') > 0) or (StrPos(Upper, 'GIUGNO') > 0) or
           (StrPos(Upper, 'LUGLIO') > 0) or (StrPos(Upper, 'AGOSTO') > 0) or
           (StrPos(Upper, 'SETTEMBRE') > 0) or (StrPos(Upper, 'OTTOBRE') > 0) or
           (StrPos(Upper, 'NOVEMBRE') > 0) or (StrPos(Upper, 'DICEMBRE') > 0) then
            exit(true);
        if IsYearSlashNumber(Trimmed) then exit(false);
        Normalized := Trimmed.Replace(' / ', '/').Replace(' /', '/').Replace('/ ', '/');
        if (StrPos(Normalized, '/') > 0) and HasDigit(Normalized) then begin
            Parts := Normalized.Split('/');
            if Parts.Count() = 3 then exit(true);
        end;
        if (StrPos(Normalized, '-') > 0) and HasDigit(Normalized) then begin
            Parts := Normalized.Split('-');
            if Parts.Count() = 3 then exit(true);
        end;
        if (StrPos(Normalized, '.') > 0) and HasDigit(Normalized) then begin
            Parts := Normalized.Split('.');
            if Parts.Count() = 3 then exit(true);
        end;
        if ParseDate(Trimmed) <> 0D then exit(true);
        exit(false);
    end;

    local procedure HasDigit(InputText: Text): Boolean
    var
        i: Integer;
        C: Char;
    begin
        for i := 1 to StrLen(InputText) do begin
            C := InputText[i];
            if (C >= 48) and (C <= 57) then exit(true);
        end;
        exit(false);
    end;

    local procedure IsAlphaNum(C: Char): Boolean
    begin
        exit(((C >= 65) and (C <= 90)) or ((C >= 97) and (C <= 122)) or ((C >= 48) and (C <= 57)));
    end;

    local procedure IsSeparatorChar(C: Char): Boolean
    begin
        exit((C = 32) or (C = 58) or (C = 46) or (C = 45) or (C = 47) or (C = 44));
    end;

    local procedure IsNumericOnly(LineText: Text): Boolean
    var
        i: Integer;
        C: Char;
        Trimmed: Text;
    begin
        Trimmed := LineText.Trim();
        if Trimmed = '' then exit(false);
        for i := 1 to StrLen(Trimmed) do begin
            C := Trimmed[i];
            if not ((C >= 48) and (C <= 57)) and (C <> 46) and (C <> 44) and (C <> 32) then exit(false);
        end;
        exit(true);
    end;

    local procedure IsPhoneLike(LineText: Text): Boolean
    var
        DigitCount: Integer;
        i: Integer;
        C: Char;
        Upper: Text;
    begin
        Upper := UpperCase(LineText.Trim());
        if StrPos(Upper, 'TEL') > 0 then exit(true);
        if StrPos(Upper, 'FAX') > 0 then exit(true);
        DigitCount := 0;
        for i := 1 to StrLen(Upper) do begin
            C := Upper[i];
            if (C >= 48) and (C <= 57) then DigitCount += 1;
        end;
        if (StrLen(Upper) > 0) and (DigitCount * 100 div StrLen(Upper) > 70) and (DigitCount >= 7) then exit(true);
        exit(false);
    end;

    local procedure NormalizeText(InputText: Text): Text
    var
        Result: Text;
        i: Integer;
        C: Char;
    begin
        Result := '';
        for i := 1 to StrLen(InputText) do begin
            C := InputText[i];
            if IsAlphaNum(C) then Result += Format(C);
        end;
        exit(Result);
    end;

    local procedure TrimLeadingSeparators(InputText: Text): Text
    var
        C: Char;
        Result: Text;
    begin
        Result := InputText;
        while StrLen(Result) > 0 do begin
            C := Result[1];
            if IsSeparatorChar(C) then
                Result := CopyStr(Result, 2)
            else
                exit(Result.Trim());
        end;
        exit('');
    end;

    local procedure SortLabelsLongestFirst(var Labels: List of [Text])
    var
        i: Integer;
        j: Integer;
        Li: Text;
        Lj: Text;
    begin
        for i := 1 to Labels.Count() - 1 do
            for j := i + 1 to Labels.Count() do begin
                Labels.Get(i, Li);
                Labels.Get(j, Lj);
                if StrLen(Lj) > StrLen(Li) then begin
                    Labels.Set(i, Lj);
                    Labels.Set(j, Li);
                end;
            end;
    end;
}