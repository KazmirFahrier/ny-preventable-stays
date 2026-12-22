# Builds preventable_ny_requests.xlsx in Excel for Windows. Every number comes from the SAS exports through Power Query.
param([string]$Exports='C:\Users\Public\PNY\exports\',[string]$Out='C:\Users\Public\PNY\preventable_ny_requests.xlsx',[string]$Log='C:\Users\Public\PNY\xl.log')
$ErrorActionPreference='Stop'; "start $(Get-Date)" | Set-Content $Log; function L($m){"$(Get-Date -f HH:mm:ss) $m" | Add-Content $Log}
$INK=0x222222; $GREY=0x666666; $PURPLE=0xB34F6C; $ORANGE=0x0A64C8; $INPUT=0xCCF2FF; $BAND=0xF8F2F4   # BGR
$xl=New-Object -ComObject Excel.Application
try{
$xl.Visible=$false; $xl.DisplayAlerts=$false; $wb=$xl.Workbooks.Add(); $wb.Queries.FastCombine=$true
while($wb.Sheets.Count -lt 9){[void]$wb.Sheets.Add([Type]::Missing,$wb.Sheets.Item($wb.Sheets.Count))}
$n=0; $S=@{}; foreach($t in 'Read me','Request','Profile','Pivot','Data','County data','Lists','Dictionary','Suppression log'){$n++; $w=$wb.Sheets.Item($n); $w.Name=$t; $S[$t]=$w; $w.Cells.Font.Name='Arial'; $w.Cells.Font.Size=10; $w.Cells.Font.Color=$INK; $w.Activate(); $xl.ActiveWindow.DisplayGridlines=$false}
function Head($w,$t,$sub){$w.Range('B2').Value2=$t; $w.Range('B2').Font.Size=16; $w.Range('B2').Font.Bold=$true; if($sub){$w.Range('B3').Value2=$sub; $w.Range('B3').Font.Color=$GREY}; $w.Columns('A').ColumnWidth=2}

# ---------- Read me
$w=$S['Read me']; Head $w 'Preventable NY: data request workbook' 'Answers "what is the preventable hospital stay rate in my area?" for any borough, county or ZIP code in New York State.'
$rows=@(@('Folder with the SAS exports',$Exports),@('',''),@('How to use it',''),@('1. Request','Pick a type of place, then a place. The answer sentence is ready to copy.'),@('2. Profile','One page to print or save as PDF for that place.'),@('3. Pivot','County rates by year, measure and region. Use the slicers.'),@('4. Refresh','When SAS writes new files, choose Data > Refresh All. The folder is set in C5 above.'),@('',''),@('Rules in this workbook',''),
@('Suppressed','A place with 1 to 10 stays shows no rate, ratio or count.'),@('Unreliable','A rate based on fewer than 20 stays is shown but flagged.'),@('Trends','A change is shown only when both years used the same version of the state''s counting software.'),@('Approximate stays','The state publishes rates, not counts. Stays are the rate times the 2020-2024 Census population.'),@('Locked cells','Formula cells on Request and Profile are locked, with no password. Only the yellow cells take input.'),@('',''),@('Source','New York State Department of Health, Adult Prevention Quality Indicators, by ZIP code and county, 2009-2023, through Health Data NY.'),@('Independence','Independent work on public data. Not a product of, or endorsed by, any government agency.'))
$r=5; foreach($p in $rows){$w.Cells.Item($r,2).Value2=$p[0]; $w.Cells.Item($r,3).Value2=$p[1]; if($p[0] -and -not $p[1]){$w.Cells.Item($r,2).Font.Size=12; $w.Cells.Item($r,2).Font.Bold=$true}; $r++}
$w.Columns('B').ColumnWidth=27; $w.Columns('C').ColumnWidth=95; $w.Range('C5:C21').WrapText=$true; $w.Range('B5:C21').VerticalAlignment=-4160; $w.Range('C5').Interior.Color=$INPUT
[void]$wb.Names.Add('DataFolder',"='Read me'!`$C`$5")

# ---------- Power Query
$Q=[ordered]@{}
$Q['Folder']='Excel.CurrentWorkbook(){[Name="DataFolder"]}[Content]{0}[Column1]'
$Q['ReadCsv']='(name as text) as table => Table.PromoteHeaders(Csv.Document(File.Contents(Folder & name), [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]), [PromoteAllScalars=true])'
$Q['AddFlag']=@'
(t as table) as table =>
// t needs Observed, Expected, Ratio and Pop. Adds Stays and Flag, and blanks suppressed cells.
let
  n = Table.AddColumn(t, "n", each if [Pop] = null or [Pop] = 0 or [Observed] = null then null else Number.Round([Observed] * [Pop] / 100000, 0, RoundingMode.AwayFromZero), type number),
  f = Table.AddColumn(n, "Flag", each if [n] = null then "Not tested" else if [n] >= 1 and [n] <= 10 then "Suppressed" else if [n] < 20 then "Unreliable" else "OK", type text),
  s = Table.AddColumn(f, "Stays", each if [Flag] = "Suppressed" then null else [n], type number),
  r = Table.AddColumn(s, "Rate", each if [Flag] = "Suppressed" then null else [Observed], type number),
  o = Table.AddColumn(r, "O/E ratio", each if [Flag] = "Suppressed" then null else [Ratio], type number)
in Table.RemoveColumns(o, {"n", "Observed", "Ratio"})
'@
$Q['ZipBase']='let t = ReadCsv("zip_funnel_2023.csv") in Table.Buffer(Table.TransformColumnTypes(t, {{"observed", type number}, {"expected", type number}, {"oe_ratio", type number}, {"pop", type number}}, "en-US"))'
$Q['CountyPop']=@'
let
  c = Table.Group(ZipBase, {"county", "pqi"}, {{"Pop", each List.Sum([pop]), type number}}),
  s = Table.AddColumn(Table.Group(ZipBase, {"pqi"}, {{"Pop", each List.Sum([pop]), type number}}), "county", each "Statewide")
in Table.Buffer(Table.Combine({c, s}))
'@
$Q['Measures']=@'
let
  t = Table.TransformColumnTypes(ReadCsv("dim_measure.csv"), {{"in_latest_year", Int64.Type}}),
  k = Table.AddColumn(t, "Order", each if [pqi] = "PQI_90" then 0 else if [measure_type] = "Composite" then 1 else 2, Int64.Type),
  s = Table.Sort(k, {{"Order", Order.Ascending}, {"pqi", Order.Ascending}}),
  i = Table.TransformColumns(Table.RemoveColumns(Table.AddIndexColumn(s, "Index", 1, 1), {"Order"}), {{"Index", each _, Int64.Type}})
in Table.RenameColumns(i, {{"pqi", "PQI"}, {"measure", "Measure"}, {"measure_type", "Type"}, {"age_base", "Ages"}, {"in_latest_year", "In latest year"}})
'@
$Q['Years']='let t = Table.TransformColumnTypes(ReadCsv("dim_year.csv"), {{"year", Int64.Type}, {"version", type text}, {"version_segment", Int64.Type}}) in Table.RenameColumns(Table.SelectColumns(t, {"year", "version", "version_segment", "note"}), {{"year", "Year"}, {"version", "Version"}, {"version_segment", "Segment"}, {"note", "Note"}})'
$Q['CountyRates']=@'
let
  t = Table.TransformColumnTypes(ReadCsv("fact_pqi_county.csv"), {{"year", Int64.Type}, {"observed", type number}, {"expected", type number}, {"oe_ratio", type number}}, "en-US"),
  j = Table.NestedJoin(t, {"county", "pqi"}, CountyPop, {"county", "pqi"}, "p", JoinKind.LeftOuter),
  e = Table.ExpandTableColumn(j, "p", {"Pop"}, {"p1"}),
  // the two retired measures are not in the 2023 file, so they use the 18-and-over population
  a = Table.SelectRows(CountyPop, each [pqi] = "PQI_90"),
  j2 = Table.ExpandTableColumn(Table.NestedJoin(e, {"county"}, a, {"county"}, "q", JoinKind.LeftOuter), "q", {"Pop"}, {"p2"}),
  p = Table.RemoveColumns(Table.AddColumn(j2, "Pop", each if [p1] <> null then [p1] else [p2], type number), {"p1", "p2"}),
  r = Table.RenameColumns(p, {{"observed", "Observed"}, {"expected", "Expected"}, {"oe_ratio", "Ratio"}, {"year", "Year"}, {"pqi", "PQI"}, {"county", "County"}, {"region", "Region"}, {"borough", "Borough"}})
in Table.Buffer(AddFlag(r))
'@
$Q['CountyData']=@'
let
  c = Table.SelectRows(CountyRates, each [County] <> "Statewide"),
  m = Table.ExpandTableColumn(Table.NestedJoin(c, {"PQI"}, Measures, {"PQI"}, "m"), "m", {"Measure"}),
  y = Table.ExpandTableColumn(Table.NestedJoin(m, {"Year"}, Years, {"Year"}, "y"), "y", {"Version"}),
  u = Table.AddColumn(y, "Above expected", each if [#"O/E ratio"] = null then null else if [#"O/E ratio"] > 1 then 1 else 0, Int64.Type),
  o = Table.SelectColumns(u, {"Year", "Version", "Measure", "Region", "County", "Rate", "Expected", "O/E ratio", "Above expected", "Flag"})
in Table.Sort(o, {{"Year", Order.Descending}, {"Measure", Order.Ascending}, {"County", Order.Ascending}})
'@
$Q['Rates']=@'
let
  // ZIP codes: every measure in the latest year, and the overall composite in every year
  z23 = Table.AddColumn(Table.SelectColumns(ZipBase, {"zip", "pqi", "observed", "expected", "oe_ratio", "pop", "funnel_result_adj"}), "Year", each 2023, Int64.Type),
  old = Table.SelectRows(ReadCsv("fact_pqi_zip.csv"), each [pqi] = "PQI_90" and [year] <> "2023" and [zip] <> "Statewide"),
  oldT = Table.TransformColumnTypes(old, {{"year", Int64.Type}, {"observed", type number}, {"expected", type number}, {"oe_ratio", type number}}, "en-US"),
  pop = Table.TransformColumnTypes(Table.SelectColumns(ReadCsv("dim_zip.csv"), {"zip", "pop18"}), {{"pop18", type number}}, "en-US"),
  oldP = Table.RenameColumns(Table.ExpandTableColumn(Table.NestedJoin(oldT, {"zip"}, pop, {"zip"}, "p", JoinKind.LeftOuter), "p", {"pop18"}), {{"pop18", "pop"}, {"year", "Year"}}),
  z = AddFlag(Table.RenameColumns(Table.Combine({z23, oldP}), {{"zip", "Place"}, {"pqi", "PQI"}, {"observed", "Observed"}, {"expected", "Expected"}, {"oe_ratio", "Ratio"}, {"pop", "Pop"}, {"funnel_result_adj", "Reading"}})),
  zg = Table.AddColumn(z, "Group", each "ZIP codes", type text),
  // counties, boroughs and the state
  c = Table.SelectRows(CountyRates, each [Year] = 2023 or [PQI] = "PQI_90"),
  cp = Table.AddColumn(c, "Place", each if [Borough] <> null and [Borough] <> "" then [Borough] else [County], type text),
  cg = Table.AddColumn(cp, "Group", each if [County] = "Statewide" then "State" else "counties", type text),
  all = Table.Combine({cg, zg}),
  m = Table.ExpandTableColumn(Table.NestedJoin(all, {"PQI"}, Measures, {"PQI"}, "m"), "m", {"Measure"}),
  k = Table.AddColumn(m, "Key", each [Place] & "|" & Text.From([Year]) & "|" & [PQI], type text),
  o = Table.SelectColumns(k, {"Key", "Group", "Place", "Year", "PQI", "Measure", "Rate", "Expected", "O/E ratio", "Stays", "Flag", "Reading"})
in Table.Sort(o, {{"Group", Order.Ascending}, {"Place", Order.Ascending}, {"Year", Order.Descending}, {"PQI", Order.Ascending}})
'@
$Q['Places']=@'
let
  z = Table.AddColumn(Table.AddColumn(Table.RenameColumns(Table.SelectColumns(ReadCsv("dim_zip.csv"), {"zip", "county", "borough"}), {{"zip", "Place"}}), "Type", each "ZIP code"), "Label", each "ZIP code " & [Place] & " (" & (if [borough] <> "" then (if [borough] = "Bronx" then "the Bronx" else [borough]) else if [county] <> "" then [county] & " County" else "county not known") & ")"),
  c = Table.Distinct(Table.SelectRows(Table.SelectColumns(CountyRates, {"County", "Borough"}), each [County] <> "Statewide")),
  cc = Table.AddColumn(Table.AddColumn(Table.AddColumn(c, "Type", each if [Borough] <> "" then "Borough" else "County"), "Place", each if [Borough] <> "" then [Borough] else [County]), "Label", each if [Place] = "Bronx" then "the Bronx" else if [Borough] <> "" then [Borough] else [County] & " County"),
  o = Table.SelectColumns(Table.Combine({cc, z}), {"Type", "Place", "Label"})
in Table.TransformColumnTypes(Table.Sort(o, {{"Type", Order.Ascending}, {"Place", Order.Ascending}}), {{"Type", type text}, {"Place", type text}, {"Label", type text}})
'@
$Q['SuppressionLog']='Table.RenameColumns(ReadCsv("qa_suppression_log.csv"), {{"table_name", "SAS table"}, {"cell", "Cell"}, {"rule", "Rule"}})'
foreach($k in $Q.Keys){[void]$wb.Queries.Add($k,$(if($Q[$k].TrimStart().StartsWith('let') -or $Q[$k].TrimStart().StartsWith('(')){$Q[$k]}else{"let x = $($Q[$k]) in x"}))}
function Load($q,$w,$cell,$tbl){
  $lo=$w.ListObjects.Add(0,"OLEDB;Provider=Microsoft.Mashup.OleDb.1;Data Source=`$Workbook`$;Location=$q;Extended Properties=`"`"",$true,1,$w.Range($cell))
  $qt=$lo.QueryTable; $qt.CommandType=2; $qt.CommandText="SELECT * FROM [$q]"; $qt.BackgroundQuery=$false; $qt.AdjustColumnWidth=$true; $qt.PreserveFormatting=$true
  [void]$qt.Refresh($false); $lo.Name=$tbl; $lo.TableStyle='TableStyleLight1'; L "$q rows $($lo.ListRows.Count)"
}
Head $S['Data'] 'Data for the Request and Profile tabs' 'Loaded by Power Query from the SAS exports. Do not type here.'; Load 'Rates' $S['Data'] 'B5' 'tblRates'
Head $S['County data'] 'Data for the Pivot tab' 'County rates for every year and measure, loaded by Power Query. Do not type here.'; Load 'CountyData' $S['County data'] 'B5' 'tblCounty'
Head $S['Lists'] 'Lists and chart helper' 'Feeds the dropdowns and the Profile chart.'; Load 'Places' $S['Lists'] 'B5' 'tblPlaces'; Load 'Measures' $S['Lists'] 'F5' 'tblMeasures'; Load 'Years' $S['Lists'] 'M5' 'tblYears'
Head $S['Suppression log'] 'Suppression log' 'Cells hidden by SAS before export. ZIP and county cells with 1 to 10 stays are flagged in the Data tabs.'; Load 'SuppressionLog' $S['Suppression log'] 'B5' 'tblSuppression'
foreach($t in 'Data','County data'){$w=$S[$t]; foreach($h in 'Rate','Expected'){$w.ListObjects.Item(1).ListColumns.Item($h).DataBodyRange.NumberFormat='#,##0.0'}; $w.ListObjects.Item(1).ListColumns.Item('O/E ratio').DataBodyRange.NumberFormat='0.00'}

$tmp=$Out -replace '\.xlsx$','_stage1.xlsx'; if(Test-Path $tmp){Remove-Item $tmp}; $wb.SaveAs($tmp,51); $wb.Close($false); $xl.Quit(); Start-Sleep 4; L 'stage 1 saved'
$xl=New-Object -ComObject Excel.Application; $xl.Visible=$false; $xl.DisplayAlerts=$false; $wb=$xl.Workbooks.Open($tmp); foreach($t in @($S.Keys)){$S[$t]=$wb.Sheets.Item($t)}

# ---------- Request
$S['Lists'].Activate()
$w=$S['Request']; Head $w 'Data request' 'Fill in the yellow cells. Everything else is calculated.'
$lab=@{5='Type of place';6='Place';8='Requested by';9='Question';10='Date needed';12='Answer to send';14='Check before sending'}; foreach($k in $lab.Keys){$w.Cells.Item($k,2).Value2=$lab[$k]; $w.Cells.Item($k,2).Font.Bold=$true}
$w.Columns('B').ColumnWidth=22; $w.Columns('C').ColumnWidth=80; $w.Range('C5:C16').WrapText=$true; $w.Range('B5:C16').VerticalAlignment=-4160; $w.Range('C5:C16').HorizontalAlignment=-4131
$w.Range('C6').NumberFormat='@'; $w.Range('C10').NumberFormat='mmmm d, yyyy'
foreach($c in 'C5','C6','C8','C9','C10'){$w.Range($c).Interior.Color=$INPUT; $w.Range($c).Locked=$false; $w.Range($c).Borders.Color=0xBBBBBB}
$w.Range('C5').Value2='Borough'; $w.Range('C6').Value2='Bronx'; $w.Range('C8').Value2='Council office (example)'; $w.Range('C9').Value2='What is the preventable hospital stay rate in the Bronx?'
[void]$wb.Names.Add('PlaceType',"=Request!`$C`$5"); [void]$wb.Names.Add('Place',"=Request!`$C`$6")
$l=$S['Lists']; $l.Range('S4').Value2='Places of the chosen type'; $l.Range('S5').Value2='Place list'; $l.Range('S6').NumberFormat='General'
L 'lists start'; $l.Range('S6').Formula2='=FILTER(tblPlaces[Place],tblPlaces[Type]=PlaceType,"")'; L 'place list ok'
$l.Range('U5').Value2='Latest year'; $l.Range('U6').Formula2='=MAX(tblYears[Year])'; [void]$wb.Names.Add('LatestYear',"=Lists!`$U`$6")
$l.Range('V5').Value2='Place is valid'; $l.Range('V6').Formula2='=ISNUMBER(XMATCH(Place,S6#))'; [void]$wb.Names.Add('PlaceOK',"=Lists!`$V`$6")
$l.Range('W5').Value2='Label'; $l.Range('W6').Formula2='=IF(PlaceOK,XLOOKUP(PlaceType&"|"&Place,tblPlaces[Type]&"|"&tblPlaces[Place],tblPlaces[Label]),"")'; [void]$wb.Names.Add('PlaceLabel',"=Lists!`$W`$6")
$l.Range('X5').Value2='Compared with'; $l.Range('X6').Formula2='=IF(PlaceType="ZIP code","ZIP codes","counties")'; [void]$wb.Names.Add('PeerGroup',"=Lists!`$X`$6")
$v=$w.Range('C5').Validation; $v.Delete(); [void]$v.Add(3,1,1,'Borough,County,ZIP code'); $v.ErrorMessage='Pick Borough, County or ZIP code.'
$v=$w.Range('C6').Validation; $v.Delete(); [void]$v.Add(3,1,1,'=Lists!$S$6#'); $v.ErrorTitle='Not on the list'; $v.ErrorMessage='Pick a place from the list. If you changed the type of place, the list has changed too.'
$w.Range('C12').Formula2=@'
=IF(NOT(PlaceOK),"Pick a place from the list in C6.",LET(k,Place&"|"&LatestYear&"|PQI_90",rate,XLOOKUP(k,tblRates[Key],tblRates[Rate],""),ratio,XLOOKUP(k,tblRates[Key],tblRates[O/E ratio],""),flag,XLOOKUP(k,tblRates[Key],tblRates[Flag],"No data"),st,XLOOKUP("Statewide|"&LatestYear&"|PQI_90",tblRates[Key],tblRates[Rate]),IF(flag="No data","The state published no "&LatestYear&" rate for "&PlaceLabel&".",IF(flag="Suppressed","The number of preventable hospital stays in "&PlaceLabel&" in "&LatestYear&" is too small to publish.",IF(flag="Unreliable",UPPER(LEFT(PlaceLabel,1))&MID(PlaceLabel,2,99)&" had fewer than 20 preventable hospital stays in "&LatestYear&". A rate based on so few is not reliable, so it should not be compared with other places.","In "&LatestYear&", "&PlaceLabel&" had "&TEXT(rate,"#,##0")&" preventable hospital stays per 100,000 adults. That is "&IF(ROUND(ratio,2)=1,"about what",TEXT(ABS(ratio-1),"0%")&IF(ratio>1," more than"," fewer than"))&" expected for its age, sex, and race and ethnicity mix. The state rate was "&TEXT(st,"#,##0")&".")))))
'@.Trim()
$w.Range('C12').Font.Size=12; $w.Range('C12').Interior.Color=$BAND; $w.Rows(12).RowHeight=66
$w.Range('C14').Formula2=@'
=IF(NOT(PlaceOK),"",LET(flag,XLOOKUP(Place&"|"&LatestYear&"|PQI_90",tblRates[Key],tblRates[Flag],"No data"),SWITCH(flag,"OK","Based on 20 or more stays.","Unreliable","Unreliable: fewer than 20 stays. Offer the county or borough rate instead.","Suppressed","Suppressed: 1 to 10 stays. Do not share the rate.","Not tested","The Census has no population for this place, so the count could not be checked.","No published rate for this place and year.")))
'@.Trim()
$w.Range('C15').Value2='The rate describes the place. It does not say why the rate is high or low.'; $w.Range('C16').Value2='Do not compare years across a change in the state''s counting software. The Profile tab shows which years compare.'

# ---------- Profile
$w=$S['Profile']; $w.Columns('A').ColumnWidth=2; $cw=@(34,10,10,11,10,13,10,12,22); for($i=0;$i -lt 9;$i++){$w.Columns($i+2).ColumnWidth=$cw[$i]}
$w.Range('B2').Formula2='=IF(PlaceOK,UPPER(LEFT(PlaceLabel,1))&MID(PlaceLabel,2,99)&": preventable hospital stays, "&LatestYear,"Pick a place on the Request tab")'; $w.Range('B2').Font.Size=16; $w.Range('B2').Font.Bold=$true
$w.Range('B3').Value2='Stays that good care outside the hospital can often prevent. Rates are per 100,000 adults.'; $w.Range('B3').Font.Color=$GREY
function Section($w,$cell,$t){$w.Range($cell).Value2=$t; $w.Range($cell).Font.Size=12; $w.Range($cell).Font.Bold=$true}
function Cols($w,$row,$names){for($i=0;$i -lt $names.Count;$i++){$c=$w.Cells.Item($row,2+$i); $c.Value2=$names[$i]; $c.Font.Color=$GREY; $c.WrapText=$true; $c.VerticalAlignment=-4107; $c.HorizontalAlignment=$(if($i){-4152}else{-4131}); $c.Borders.Item(9).Color=0x999999}}
Section $w 'B5' 'Every measure, latest year'; Cols $w 6 @('Measure','Rate','Expected rate','Observed ÷ expected','State rate','Rank, highest ratio first','Approx. stays','Reliability','Compared with chance')
$w.Range('B7').Formula2='=FILTER(tblMeasures[Measure],tblMeasures[In latest year]=1)'
$key='LET(m,XLOOKUP(B7#,tblMeasures[Measure],tblMeasures[PQI]),k,IF(PlaceOK,Place,"?")&"|"&LatestYear&"|"&m,{0})'
function PF($body){'='+$key.Replace('{0}',$body)}
$w.Range('C7').Formula2=PF 'v,XLOOKUP(k,tblRates[Key],tblRates[Rate],""),IF(v="","–",v)'
$w.Range('D7').Formula2=PF 'v,XLOOKUP(k,tblRates[Key],tblRates[Expected],""),IF(v="","–",v)'
$w.Range('E7').Formula2=PF 'v,XLOOKUP(k,tblRates[Key],tblRates[O/E ratio],""),IF(v="","–",v)'
$w.Range('F7').Formula2='=LET(m,XLOOKUP(B7#,tblMeasures[Measure],tblMeasures[PQI]),XLOOKUP("Statewide|"&LatestYear&"|"&m,tblRates[Key],tblRates[Rate],"–"))'
$w.Range('G7').Formula2=PF 'v,XLOOKUP(k,tblRates[Key],tblRates[O/E ratio],""),f,XLOOKUP(k,tblRates[Key],tblRates[Flag],""),n,COUNTIFS(tblRates[Group],PeerGroup,tblRates[Year],LatestYear,tblRates[PQI],m,tblRates[Flag],"OK"),r,1+COUNTIFS(tblRates[Group],PeerGroup,tblRates[Year],LatestYear,tblRates[PQI],m,tblRates[Flag],"OK",tblRates[O/E ratio],">"&v),IF(f="OK",r&" of "&TEXT(n,"#,##0"),"–")'
$w.Range('H7').Formula2=PF 'f,XLOOKUP(k,tblRates[Key],tblRates[Flag],"No data"),v,XLOOKUP(k,tblRates[Key],tblRates[Stays],""),IF(f="Suppressed","1 to 10",IF(OR(PlaceOK=FALSE),"–",IF((f="No data")+(f="Not tested"),"–",v)))'
$w.Range('I7').Formula2=PF 'XLOOKUP(k,tblRates[Key],tblRates[Flag],"No data")'
$w.Range('J7').Formula2=PF 'v,XLOOKUP(k,tblRates[Key],tblRates[Reading],""),f,XLOOKUP(k,tblRates[Key],tblRates[Flag],""),IF((v="")+(f<>"OK"),"–",v)'
$w.Range('C7:D22').NumberFormat='#,##0'; $w.Range('F7:F22').NumberFormat='#,##0'; $w.Range('H7:H22').NumberFormat='#,##0'; $w.Range('E7:E22').NumberFormat='0.00'; $w.Range('B7:J7').Font.Bold=$true
$w.Range('B23').Formula2='="Ranks compare "&PeerGroup&" with 20 or more stays. "&IF(PlaceType="ZIP code","The last column uses funnel limits widened for ordinary differences between ZIP codes.","The last column is worked out for ZIP codes only.")'; $w.Range('B23').Font.Color=$GREY; $w.Range('B23').Font.Size=9
Section $w 'B25' 'Overall composite, year by year'; Cols $w 26 @('Year','Software version','Rate','Expected rate','Observed ÷ expected','Change from prior year','Reliability')
$w.Range('B27').Formula2='=SORT(tblYears[Year])'; $w.Range('C27').Formula2='=SUBSTITUTE(XLOOKUP(B27#,tblYears[Year],tblYears[Version]),"v","")'
$yk='LET(k,IF(PlaceOK,Place,"?")&"|"&B27#&"|PQI_90",{0})'; function PY($b){'='+$yk.Replace('{0}',$b)}
$w.Range('D27').Formula2=PY 'v,XLOOKUP(k,tblRates[Key],tblRates[Rate],""),IF(v="","–",v)'
$w.Range('E27').Formula2=PY 'v,XLOOKUP(k,tblRates[Key],tblRates[Expected],""),IF(v="","–",v)'
$w.Range('F27').Formula2=PY 'v,XLOOKUP(k,tblRates[Key],tblRates[O/E ratio],""),IF(v="","–",v)'
$w.Range('G27').Formula2='=LET(y,B27#,v,C27#,r,D27#,f,H27#,pv,XLOOKUP(y-1,y,v,""),pr,XLOOKUP(y-1,y,r,""),pf,XLOOKUP(y-1,y,f,""),IF(y=MIN(y),"first year",IF(pv<>v,"new version",IF((f<>"OK")+(pf<>"OK"),"–",IFERROR(r/pr-1,"–")))))'
$w.Range('H27').Formula2=PY 'XLOOKUP(k,tblRates[Key],tblRates[Flag],"No data")'
$w.Range('B27:B41').NumberFormat='0'; $w.Range('B27:B41').HorizontalAlignment=-4131; $w.Range('D27:E41').NumberFormat='#,##0'; $w.Range('F27:F41').NumberFormat='0.00'; $w.Range('G27:G41').NumberFormat='+0.0%;-0.0%;0.0%'
$w.Range('C7:J22').HorizontalAlignment=-4152; $w.Range('C27:H41').HorizontalAlignment=-4152; $w.Range('B7:J41').VerticalAlignment=-4108; $w.Range('B26:J26').VerticalAlignment=-4107
foreach($a in 'E7:E22','F27:F41'){$rg=$w.Range($a); $f=$a.Split(':')[0]; $c=$rg.FormatConditions.Add(2,0,"=AND(ISNUMBER($f),$f>=1.1)"); $c.Font.Color=$ORANGE; $c.Font.Bold=$true; $c=$rg.FormatConditions.Add(2,0,"=AND(ISNUMBER($f),$f<=0.9)"); $c.Font.Color=$PURPLE; $c.Font.Bold=$true}
for($r=7;$r -le 41;$r++){if($r -ne 24 -and $r -ne 26){$w.Rows($r).RowHeight=17}; if($r -le 22 -or $r -ge 27){$w.Range("B${r}:$(if($r -le 22){'J'}else{'H'})$r").Borders.Item(9).Color=0xE4E4E4}}
# chart helper: one column per software version, so the line breaks where the software changed
$l.Range('Z4').Value2='Chart: overall composite rate, one column per software version'; $l.Range('Z5').Value2='Year'; $l.Range('Z6').Formula2='=SORT(tblYears[Year])'
for($i=1;$i -le 8;$i++){$c=$l.Cells.Item(5,26+$i); $c.Value2="Version $i"; $l.Cells.Item(6,26+$i).Formula2="=LET(s,XLOOKUP(Z6#,tblYears[Year],tblYears[Segment]),r,Profile!D27#,IF((s=$i)*ISNUMBER(r),r,NA()))"}
$co=$w.ChartObjects().Add($w.Range('B44').Left,$w.Range('B44').Top,$w.Range('B44:J44').Width,224); $co.Name='Trend'; $ch=$co.Chart; $ch.ChartType=65
while($ch.SeriesCollection().Count -gt 0){[void]$ch.SeriesCollection(1).Delete()}
for($i=1;$i -le 8;$i++){$se=$ch.SeriesCollection().NewSeries(); $co2=$l.Cells.Item(6,26+$i).Address($false,$false) -replace '\d',''; $se.Values="=Lists!`$$co2`$6:`$$co2`$20"; $se.XValues='=Lists!$Z$6:$Z$20'; $se.Name="Version $i"; $se.Format.Line.ForeColor.RGB=$PURPLE; $se.Format.Line.Weight=2; $se.MarkerStyle=8; $se.MarkerSize=6; $se.MarkerBackgroundColor=$PURPLE; $se.MarkerForegroundColor=$PURPLE}
$ch.HasLegend=$false; $ch.HasTitle=$false; $ax=$ch.Axes(2); $ax.MinimumScale=0; $ax.TickLabels.NumberFormat='#,##0'; $ax.MajorGridlines.Format.Line.ForeColor.RGB=0xE4E4E4; $ax.HasTitle=$true; $ax.AxisTitle.Text='Stays per 100,000 adults'; $ch.ChartArea.Format.Line.Visible=0; $ch.ChartArea.Font.Name='Arial'; $ch.ChartArea.Font.Size=9
$w.Shapes.Item('Trend').AlternativeText='Line chart of the overall composite rate by year for the chosen place. The line breaks at each change of software version.'
Section $w 'B43' 'The line breaks where the counting software changed'
$w.Range('B62').Value2='Source: Health Data NY, Adult Prevention Quality Indicators. Independent work on public data. Not a product of, or endorsed by, any government agency.'; $w.Range('B62').Font.Size=8; $w.Range('B62').Font.Color=$GREY
$p=$w.PageSetup; $p.PrintArea='$B$2:$J$62'; $p.Zoom=$false; $p.FitToPagesWide=1; $p.FitToPagesTall=1; $p.Orientation=1; $p.CenterHorizontally=$true
Start-Sleep 3; while(-not $xl.Ready){Start-Sleep 1}; L 'profile done'

# ---------- Pivot
$w=$S['Pivot']; Head $w 'County rates by year, measure and region' 'Keep one year and one measure selected. An average over several years would mix software versions.'
$pc=$wb.PivotCaches().Create(1,'tblCounty',8)
$pt=$pc.CreatePivotTable($w.Range('B21'),'ptCounty'); $pt2=$pc.CreatePivotTable($w.Range('H21'),'ptRegion')
$pt.ManualUpdate=$true; $i=1; foreach($f in 'Region','County'){$pf=$pt.PivotFields($f); $pf.Orientation=1; $pf.Position=$i; $i++}
$pt.RowAxisLayout(1); $pt.PivotFields('Region').Subtotals(1)=$false
foreach($d in @(@('Rate','Rate per 100,000','#,##0'),@('Expected','Expected rate','#,##0'),@('O/E ratio','Observed ÷ expected','0.00'))){$x=$pt.AddDataField($pt.PivotFields($d[0]),$d[1],-4106); $x.NumberFormat=$d[2]}
$pt.RowGrand=$false; $pt.ColumnGrand=$false; $pt.ManualUpdate=$false; $pt.TableStyle2='PivotStyleLight1'
$f=$pt2.PivotFields('Region'); $f.Orientation=1; $f.Caption='Region '
$x=$pt2.AddDataField($pt2.PivotFields('Above expected'),'Counties above expected',-4157); $x=$pt2.AddDataField($pt2.PivotFields('O/E ratio'),'Counties with a rate',-4113)
$pt2.CompactLayoutRowHeader='Region'; $pt2.TableStyle2='PivotStyleLight1'
$w.Columns('B').ColumnWidth=21; $w.Columns('C').ColumnWidth=15; foreach($c in 'D','E','F'){$w.Columns($c).ColumnWidth=14}; $w.Columns('G').ColumnWidth=4; $w.Columns('H').ColumnWidth=21; $w.Columns('I').ColumnWidth=16; $w.Columns('J').ColumnWidth=16; $pt.HasAutoFormat=$false; $pt2.HasAutoFormat=$false
$w.Range('B21:J21').WrapText=$true
$m=[Type]::Missing; $top=$w.Range('B5').Top; $spec=@(@('Year',$w.Range('B5').Left,150,3),@('Measure',($w.Range('B5').Left+160),350,2),@('Region',($w.Range('B5').Left+520),240,2)); $caches=@{}
foreach($sp in $spec){$sc=$wb.SlicerCaches.Add2($pt,$sp[0]); $sc.PivotTables.AddPivotTable($pt2); $sl=$sc.Slicers.Add($w,$m,"Slicer $($sp[0])",$sp[0],$top,$sp[1],$sp[2],195); $sl.NumberOfColumns=$sp[3]; $sl.Style='SlicerStyleLight1'; $sl.RowHeight=15; $caches[$sp[0]]=$sc}
$pt.ManualUpdate=$true; $pt2.ManualUpdate=$true
foreach($pr in @(@('Year','2023'),@('Measure','Overall composite'))){foreach($it in @($caches[$pr[0]].SlicerItems)){if($it.Name -ne $pr[1]){$it.Selected=$false}}}
$pt.ManualUpdate=$false; $pt2.ManualUpdate=$false
$w.PageSetup.Orientation=2; $w.PageSetup.Zoom=$false; $w.PageSetup.FitToPagesWide=1; $w.PageSetup.FitToPagesTall=$false; $w.PageSetup.PrintTitleRows='$21:$21'
L 'pivot done'

# ---------- Dictionary
$w=$S['Dictionary']; Head $w 'Data dictionary' 'Every column in the Data tabs.'
$d=@(@('Column','Tab','Meaning'),@('Key','Data','Place, year and measure code joined by |. The Request and Profile formulas look up this value.'),@('Group','Data','What a place is ranked against: ZIP codes, counties (boroughs are counties) or State.'),@('Place','Data','ZIP code, county or borough name. Boroughs use the borough name, such as Brooklyn for Kings County.'),@('Year','Both','Year of discharge. The 2015 file covers October 2014 to September 2015.'),@('PQI','Data','Prevention Quality Indicator code from the federal Agency for Healthcare Research and Quality.'),@('Measure','Both','Plain name of the measure.'),@('Version','County data','Version of the counting software the state used for that year. Do not compare years with different versions.'),@('Region','County data','Region of the state.'),@('County','County data','County name.'),@('Rate','Both','Observed stays per 100,000 adults, published by the state. Blank when suppressed.'),@('Expected','Both','Stays per 100,000 adults expected for the place''s age, sex, and race and ethnicity mix, published by the state.'),@('O/E ratio','Both','Rate divided by expected rate. 1.00 is as expected; 1.25 is 25% more. Blank when suppressed.'),@('Stays','Data','Approximate number of stays: rate times 2020-2024 Census population of the right ages. Blank when 1 to 10.'),@('Flag','Both','OK: 20 or more stays. Unreliable: fewer than 20. Suppressed: 1 to 10. Not tested: no Census population.'),@('Reading','Data','ZIP codes, latest year only: position against funnel limits widened for overdispersion.'),@('Above expected','County data','1 when the ratio is above 1, otherwise 0.'))
$r=5; foreach($x in $d){for($i=0;$i -lt 3;$i++){$w.Cells.Item($r,2+$i).Value2=$x[$i]}; $r++}
$w.Range('B5:D5').Font.Bold=$true; $w.Range('B5:D5').Borders.Item(9).Color=0x999999; $w.Columns('B').ColumnWidth=18; $w.Columns('C').ColumnWidth=14; $w.Columns('D').ColumnWidth=105; $w.Columns('D').WrapText=$true

$p=$S['Request'].PageSetup; $p.Zoom=$false; $p.FitToPagesWide=1; $p.FitToPagesTall=1; $p.Orientation=2; $p=$S['Read me'].PageSetup; $p.Zoom=$false; $p.FitToPagesWide=1; $p.FitToPagesTall=1; $p.Orientation=2
Start-Sleep 2
# freeze panes last: this Excel build crashes when a formula spills while a sheet with frozen panes is active
foreach($t in 'Data','County data'){$S[$t].Activate(); $xl.ActiveWindow.ScrollRow=1; $xl.ActiveWindow.SplitColumn=0; $xl.ActiveWindow.SplitRow=5; $xl.ActiveWindow.FreezePanes=$true}
foreach($t in 'Request','Profile'){$S[$t].Protect([Type]::Missing,$true,$true)|Out-Null}
foreach($t in 'Suppression log','Dictionary','Lists','County data','Data','Pivot','Profile','Read me','Request'){$S[$t].Activate(); $xl.ActiveWindow.ScrollRow=1; $xl.ActiveWindow.ScrollColumn=1; [void]$S[$t].Range($(if($t -eq 'Request'){'C6'}else{'A1'})).Select()}
$wb.Title='Preventable NY data request workbook'
$xl.CalculateFull(); if(Test-Path $Out){Remove-Item $Out}; $wb.SaveAs($Out,51); L "saved $((Get-Item $Out).Length)"
}catch{L "ERR line $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)"}
finally{if($wb){$wb.Close($false)}; $xl.Quit(); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl); L 'end'}
