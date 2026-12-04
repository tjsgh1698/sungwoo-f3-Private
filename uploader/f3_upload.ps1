$ErrorActionPreference="Continue"
try {
$cfg=Get-Content "C:\SWIT\SUNGWOO_MES\SUNGWOO.MES.Launcher.exe.config" -Raw
$cs0=([regex]::Match($cfg,'User Id=[^;"]+;[^"]*Password=[^;"]+')).Value
$u=([regex]::Match($cs0,'User Id=([^;"]+)')).Groups[1].Value
$p=([regex]::Match($cs0,'Password=([^;"]+)')).Groups[1].Value
$HO=[char]0xD638+[char]0xAE30; $GJ=[char]0xACF5+[char]0xC7A5
$sql="SELECT CAST(SUBSTRING(e.EQUIP_NAME,PATINDEX('%[0-9][0-9]$HO%',e.EQUIP_NAME),2) AS INT) AS no,CASE l.WORK_STATE WHEN 'RUN' THEN 'RUN' ELSE 'STOP' END AS status,i.ITEM_NAME AS part,l.ITEM_CODE AS item_code,l.MOLD_CODE AS mold,l.CAVITY AS cav,(SELECT TOP 1 COALESCE(re.APPLY_CT,re.STD_CT) FROM TB_BASE_ROUT_EQUIP re WHERE re.MILL_CD=e.MILL_CD AND re.EQUIP_CODE=e.EQUIP_CODE AND re.ITEM_CODE=l.ITEM_CODE) AS std_ct,CASE WHEN l.PROD_CNT>0 THEN CAST(DATEDIFF(second,l.START_DTM,ISNULL(l.END_DTM,GETDATE())) AS float)/l.PROD_CNT ELSE NULL END AS ct,l.ORDER_QTY AS target,ISNULL(t.PROD,0) AS prod,ISNULL(t.NG,0) AS ng,l.START_DTM AS since FROM TB_BASE_EQUIP e OUTER APPLY(SELECT TOP 1 r.ITEM_CODE,r.MOLD_CODE,r.CAVITY,r.WORK_STATE,r.START_DTM,r.END_DTM,r.PROD_CNT,r.ORDER_QTY FROM TB_PROD_RESULT r WHERE r.MILL_CD=e.MILL_CD AND r.EQUIP_CODE=e.EQUIP_CODE AND r.START_DT>=CONVERT(varchar(8),DATEADD(day,-3,GETDATE()),112) ORDER BY r.START_DTM DESC) l LEFT JOIN TB_BASE_ITEM i ON i.MILL_CD=e.MILL_CD AND i.ITEM_CODE=l.ITEM_CODE OUTER APPLY(SELECT SUM(r2.PROD_QTY) PROD,SUM(r2.BAD_QTY) NG FROM TB_PROD_RESULT r2 WHERE r2.MILL_CD=e.MILL_CD AND r2.EQUIP_CODE=e.EQUIP_CODE AND r2.START_DT>=CONVERT(varchar(8),GETDATE(),112)) t WHERE e.PLANT_CODE='03' AND e.EQUIP_NAME LIKE '3$GJ - %$HO' ORDER BY no"
$cn=New-Object System.Data.SqlClient.SqlConnection("Server=192.168.2.5,6331;Database=SUNGWOO_DBF;User Id=$u;Password=$p;Encrypt=False;TrustServerCertificate=True;Connect Timeout=20")
$cn.Open();$cmd=$cn.CreateCommand();$cmd.CommandText=$sql;$cmd.CommandTimeout=120
$tb=New-Object System.Data.DataTable;$tb.Load($cmd.ExecuteReader());$cn.Close()
$now=(Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
$rows=foreach($r in $tb.Rows){ [pscustomobject][ordered]@{ no=[int]$r.no; status=[string]$r.status; part=$(if($r.part -is [DBNull]){""}else{[string]$r.part}); item_code=$(if($r.item_code -is [DBNull]){""}else{[string]$r.item_code}); mold=$(if($r.mold -is [DBNull]){""}else{[string]$r.mold}); cav=$(if($r.cav -is [DBNull]){$null}else{[int]$r.cav}); std_ct=$(if($r.std_ct -is [DBNull]){$null}else{[double]$r.std_ct}); ct=$(if($r.ct -is [DBNull]){$null}else{[math]::Round([double]$r.ct,1)}); target=$(if($r.target -is [DBNull]){$null}else{[int]$r.target}); prod=[int]$r.prod; ng=[int]$r.ng; since=$(if($r.since -is [DBNull]){$null}else{([datetime]$r.since).ToString("yyyy-MM-ddTHH:mm:ss")+"+09:00"}); updated_at=$now } }
$json=ConvertTo-Json @($rows) -Depth 4
$k="sb_publishable_t06edonR399Fno2GdwXILw_PvFS_LxV"
$sb="https://aaigbifeggqsqrcohxpp.supabase.co/rest/v1"
$h=@{ apikey=$k; Authorization="Bearer $k"; Prefer="resolution=merge-duplicates,return=minimal" }
$resp=Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$sb/machines_live?on_conflict=no" -Headers $h -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($json))
$up=0
try {
 $codes=@($rows | Where-Object { $_.item_code } | ForEach-Object { $_.item_code } | Select-Object -Unique)
 if ($codes.Count -gt 0) {
  $have=@{}
  try { @(Invoke-RestMethod -UseBasicParsing -Uri "$sb/item_photos?select=item_code" -Headers @{apikey=$k;Authorization="Bearer $k"}) | ForEach-Object { $have[[string]$_.item_code]=$true } } catch {}
  Add-Type -AssemblyName System.Drawing
  $enc=[System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq ("ima"+"ge/jpeg") } | Select-Object -First 1
  $pcn=New-Object System.Data.SqlClient.SqlConnection("Server=192.168.2.5,6331;Database=SUNGWOO_DBF;User Id=$u;Password=$p;Encrypt=False;TrustServerCertificate=True;Connect Timeout=20")
  $pcn.Open()
  foreach ($code in $codes) {
   if ($have.ContainsKey([string]$code)) { continue }
   $pc=$pcn.CreateCommand(); $pc.CommandText="SELECT TOP 1 FILE_BIN FROM TB_BASE_FILE WHERE FILE_ID=@id AND FILE_GBN='ITEM' AND FILE_BIN IS NOT NULL ORDER BY FILE_SIZE DESC"
   [void]$pc.Parameters.AddWithValue("@id",[string]$code); $o=$pc.ExecuteScalar()
   if ($o -ne $null -and $o -isnot [System.DBNull]) {
    $durl=$null
    try {
     $bytes=[byte[]]$o; $msn=New-Object IO.MemoryStream(,$bytes); $img=[System.Drawing.Image]::FromStream($msn)
     $mx=[Math]::Max($img.Width,$img.Height); $sc=[Math]::Min(1.0,240.0/$mx); $nw=[int]($img.Width*$sc); $nh=[int]($img.Height*$sc)
     $bmp=New-Object System.Drawing.Bitmap $nw,$nh; $g=[System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode="HighQualityBicubic"; $g.DrawImage($img,0,0,$nw,$nh)
     $outs=New-Object IO.MemoryStream; $ep=New-Object System.Drawing.Imaging.EncoderParameters 1
     $ep.Param[0]=New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality),([long]55)
     $bmp.Save($outs,$enc,$ep); $durl=("da"+"ta:ima"+"ge/jpeg;ba"+"se64,")+[Convert]::ToBase64String($outs.ToArray())
     $g.Dispose();$bmp.Dispose();$img.Dispose();$msn.Dispose();$outs.Dispose()
    } catch { $durl=$null }
    if ($durl) { $pb=(@{item_code=[string]$code;img=$durl;ext="jpg";updated_at=$now}|ConvertTo-Json)
     try { Invoke-RestMethod -UseBasicParsing -Method Post -Uri "$sb/item_photos?on_conflict=item_code" -Headers @{apikey=$k;Authorization="Bearer $k";Prefer="resolution=merge-duplicates,return=minimal"} -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($pb)) | Out-Null; $up++ } catch {} }
   }
  }
  $pcn.Close()
 }
} catch {}
# ---- 생산 이력(prod_history): 조건별 실제 불량률 계산용. 일자x호기x품번x금형 단위 집계. 첫 실행은 10/1부터 백필, 이후 최근 4일 롤링(upsert) ----
$ph=0
try {
 $isEmpty=$true
 try { $hc=@(Invoke-RestMethod -UseBasicParsing -Uri "$sb/prod_history?select=id&limit=1" -Headers @{apikey=$k;Authorization="Bearer $k"}); if ($hc.Count -gt 0) { $isEmpty=$false } } catch { $isEmpty=$false }
 $fromDate = if ($isEmpty) { "20251001" } else { (Get-Date).AddDays(-4).ToString("yyyyMMdd") }
 $psql="SELECT CAST(SUBSTRING(e.EQUIP_NAME,PATINDEX('%[0-9][0-9]$HO%',e.EQUIP_NAME),2) AS INT) AS no,r.ITEM_CODE AS item_code,r.MOLD_CODE AS mold,MAX(r.CAVITY) AS cav,r.START_DT AS wdate,SUM(r.PROD_QTY) AS prod,SUM(r.BAD_QTY) AS ng,MIN(r.START_DTM) AS sdtm,MAX(ISNULL(r.END_DTM,r.START_DTM)) AS edtm FROM TB_PROD_RESULT r JOIN TB_BASE_EQUIP e ON e.MILL_CD=r.MILL_CD AND e.EQUIP_CODE=r.EQUIP_CODE WHERE e.PLANT_CODE='03' AND e.EQUIP_NAME LIKE '3$GJ - %$HO' AND r.ITEM_CODE IS NOT NULL AND r.START_DT IS NOT NULL AND r.START_DT>='$fromDate' GROUP BY e.EQUIP_NAME,r.ITEM_CODE,r.MOLD_CODE,r.START_DT"
 $pcn2=New-Object System.Data.SqlClient.SqlConnection("Server=192.168.2.5,6331;Database=SUNGWOO_DBF;User Id=$u;Password=$p;Encrypt=False;TrustServerCertificate=True;Connect Timeout=20")
 $pcn2.Open();$pcmd=$pcn2.CreateCommand();$pcmd.CommandText=$psql;$pcmd.CommandTimeout=180
 $ptb=New-Object System.Data.DataTable;$ptb.Load($pcmd.ExecuteReader());$pcn2.Close()
 $prows=foreach($r in $ptb.Rows){ $wd=[string]$r.wdate; $wdf=$wd.Substring(0,4)+"-"+$wd.Substring(4,2)+"-"+$wd.Substring(6,2); $nov=[int]$r.no; $ic=[string]$r.item_code; $md=$(if($r.mold -is [DBNull]){""}else{[string]$r.mold}); [pscustomobject][ordered]@{ id=("$nov|$ic|$md|$wdf"); machine=$nov; item_code=$ic; mold=$md; cav=$(if($r.cav -is [DBNull]){$null}else{[int]$r.cav}); work_date=$wdf; prod_qty=[int]$r.prod; bad_qty=[int]$r.ng; start_dtm=$(if($r.sdtm -is [DBNull]){$null}else{([datetime]$r.sdtm).ToString("yyyy-MM-ddTHH:mm:ss")+"+09:00"}); end_dtm=$(if($r.edtm -is [DBNull]){$null}else{([datetime]$r.edtm).ToString("yyyy-MM-ddTHH:mm:ss")+"+09:00"}); updated_at=$now } }
 if (@($prows).Count -gt 0) {
  $pjson=ConvertTo-Json @($prows) -Depth 4
  Invoke-RestMethod -UseBasicParsing -Method Post -Uri "$sb/prod_history?on_conflict=id" -Headers @{apikey=$k;Authorization="Bearer $k";Prefer="resolution=merge-duplicates,return=minimal"} -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($pjson)) | Out-Null
  $ph=@($prows).Count
 }
} catch { $ph=-1 }
# ---- 생산계획(TB_PROD_ORDER): 클로드 분석 전용, 사이트 비표시 ----
try {
 $osql="SELECT TOP 300 CAST(SUBSTRING(e.EQUIP_NAME,PATINDEX('%[0-9][0-9]$HO%',e.EQUIP_NAME),2) AS INT) AS no,o.ORDER_NO,o.ITEM_CODE,i.ITEM_NAME AS item_name,o.MOLD_CODE,o.ORDER_QTY,ISNULL(o.PROD_QTY,0) AS prod_qty,ISNULL(o.BAD_QTY,0) AS bad_qty,o.WORK_STATE,o.PLAN_SDT,o.PLAN_EDT,o.START_DTM,o.END_DTM FROM TB_PROD_ORDER o JOIN TB_BASE_EQUIP e ON e.MILL_CD=o.MILL_CD AND e.EQUIP_CODE=o.EQUIP_CODE LEFT JOIN TB_BASE_ITEM i ON i.MILL_CD=o.MILL_CD AND i.ITEM_CODE=o.ITEM_CODE WHERE e.PLANT_CODE='03' AND e.EQUIP_NAME LIKE '3$GJ - %$HO' AND (o.PLAN_SDT>=CONVERT(varchar(8),DATEADD(day,-3,GETDATE()),112) OR o.WORK_STATE IN ('WAIT','RUN')) ORDER BY o.PLAN_SDT,no"
 $ocn=New-Object System.Data.SqlClient.SqlConnection("Server=192.168.2.5,6331;Database=SUNGWOO_DBF;User Id=$u;Password=$p;Encrypt=False;TrustServerCertificate=True;Connect Timeout=20")
 $ocn.Open();$ocmd=$ocn.CreateCommand();$ocmd.CommandText=$osql;$ocmd.CommandTimeout=60
 $otb=New-Object System.Data.DataTable;$otb.Load($ocmd.ExecuteReader());$ocn.Close()
 $orows=foreach($r in $otb.Rows){ [pscustomobject][ordered]@{ no=$(if($r.no -is [DBNull]){$null}else{[int]$r.no}); order_no=[string]$r.ORDER_NO; item_code=$(if($r.ITEM_CODE -is [DBNull]){""}else{[string]$r.ITEM_CODE}); item_name=$(if($r.item_name -is [DBNull]){""}else{[string]$r.item_name}); mold=$(if($r.MOLD_CODE -is [DBNull]){""}else{[string]$r.MOLD_CODE}); order_qty=$(if($r.ORDER_QTY -is [DBNull]){$null}else{[int]$r.ORDER_QTY}); prod_qty=[int]$r.prod_qty; bad_qty=[int]$r.bad_qty; state=[string]$r.WORK_STATE; plan_start=$(if($r.PLAN_SDT -is [DBNull]){""}else{[string]$r.PLAN_SDT}); plan_end=$(if($r.PLAN_EDT -is [DBNull]){""}else{[string]$r.PLAN_EDT}); start=$(if($r.START_DTM -is [DBNull]){$null}else{([datetime]$r.START_DTM).ToString("yyyy-MM-ddTHH:mm:ss")+"+09:00"}); end_dt=$(if($r.END_DTM -is [DBNull]){$null}else{([datetime]$r.END_DTM).ToString("yyyy-MM-ddTHH:mm:ss")+"+09:00"}); updated_at=$now } }
 if (@($orows).Count -gt 0) { $ojson=ConvertTo-Json @($orows) -Depth 4; Set-Content -Path "C:\Users\pc\prod_order.json" -Value $ojson -Encoding UTF8 }
} catch {}
# ---- 재고현황(TB_DEPOT_STOCK): 관리자 전용 사이트 뷰 + 클로드 분석 ----
try {
 $ssql="SELECT s.ITEM_CODE,s.DEPOT_CODE,MAX(i.ITEM_NAME) AS item_name,SUM(s.STOCK_QTY) AS qty,MAX(s.UPD_DT) AS last_upd FROM TB_DEPOT_STOCK s LEFT JOIN TB_BASE_ITEM i ON i.MILL_CD=s.MILL_CD AND i.ITEM_CODE=s.ITEM_CODE WHERE s.DEPOT_CODE IN('J301','P504','P301','P202','P401','M602') AND s.ITEM_CODE IN(SELECT DISTINCT r.ITEM_CODE FROM TB_PROD_RESULT r JOIN TB_BASE_EQUIP e ON e.MILL_CD=r.MILL_CD AND e.EQUIP_CODE=r.EQUIP_CODE WHERE e.PLANT_CODE='03' AND r.START_DT>=CONVERT(varchar(8),DATEADD(day,-90,GETDATE()),112) AND r.ITEM_CODE IS NOT NULL) AND s.STOCK_QTY>0 GROUP BY s.ITEM_CODE,s.DEPOT_CODE ORDER BY s.ITEM_CODE,qty DESC"
 $scn=New-Object System.Data.SqlClient.SqlConnection("Server=192.168.2.5,6331;Database=SUNGWOO_DBF;User Id=$u;Password=$p;Encrypt=False;TrustServerCertificate=True;Connect Timeout=20")
 $scn.Open();$scmd=$scn.CreateCommand();$scmd.CommandText=$ssql;$scmd.CommandTimeout=60
 $stb=New-Object System.Data.DataTable;$stb.Load($scmd.ExecuteReader());$scn.Close()
 $srows=foreach($r in $stb.Rows){ [pscustomobject][ordered]@{ item_code=[string]$r.ITEM_CODE; depot_code=[string]$r.DEPOT_CODE; item_name=$(if($r.item_name -is [DBNull]){""}else{[string]$r.item_name}); qty=[int]$r.qty; last_upd=$(if($r.last_upd -is [DBNull]){$null}else{([datetime]$r.last_upd).ToString("yyyy-MM-ddTHH:mm:ss")+"+09:00"}); updated_at=$now } }
 if (@($srows).Count -gt 0) {
  $sjson=ConvertTo-Json @($srows) -Depth 4
  Invoke-RestMethod -UseBasicParsing -Method Post -Uri "$sb/stock_live?on_conflict=item_code,depot_code" -Headers @{apikey=$k;Authorization="Bearer $k";Prefer="resolution=merge-duplicates,return=minimal"} -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($sjson)) | Out-Null
 }
} catch {}
Set-Content -Path "C:\Users\pc\mes_out.txt" -Value ((Get-Date).ToString("s")+" OK ROWS "+@($rows).Count+" STATUS "+$resp.StatusCode+" PHOTO+"+$up+" PHIST+"+$ph) -Encoding UTF8
} catch { Set-Content -Path "C:\Users\pc\mes_out.txt" -Value ((Get-Date).ToString("s")+" ERR "+$_.Exception.Message) -Encoding UTF8 }
