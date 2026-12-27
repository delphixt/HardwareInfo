unit uHwTypes;

{ 公共数据结构、格式化工具与文本报告生成。
  兼容 Delphi 7（ANSI 字符串、无泛型/无内联变量）。 }

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics;

const
  AppName = '硬件信息查看器';
  AppVersion = '1.0.0';
  AppCaption = '硬件信息查看器 · HardwareInfo';

  { 后台采集线程通知主窗体的自定义消息 }
  WM_HW_FULL_READY = WM_APP + 211;
  WM_HW_GPU_READY  = WM_APP + 212;

  { 界面配色（TColor 为 BGR 字节序） }
  ClrPageBg      = $00F6F4F3;  // #F3F4F6
  ClrTopBg       = $00FFFFFF;
  ClrToolBg      = $00FDFBF9;  // #F9FAFB
  ClrBorder      = $00EBE7E5;  // #E5E7EB
  ClrAccent      = $00EB6325;  // #2563EB
  ClrAccentDark  = $00D74E1D;  // #1D4ED8
  ClrAccentLight = $00F8A560;  // #60A5F8
  ClrGreen       = $0081B910;  // #10B981
  ClrAmber       = $000B9EF5;  // #F59E0B
  ClrRed         = $004444EF;  // #EF4444
  ClrPurple      = $00F65C8B;  // #8B5CF6
  ClrText        = $0037291F;  // #1F2937
  ClrTextSub     = $008C7B6B;  // #6B7B8C
  ClrHover       = $00F7E8D8;  // #D8E8F7

type
  THwRow = class
  public
    Name: string;
    Value: string;
    Hint: string;
  end;

  THwGroup = class
  private
    FRows: TList;
    function GetRowCount: Integer;
    function GetRow(Index: Integer): THwRow;
  public
    Name: string;
    constructor Create(const AName: string);
    destructor Destroy; override;
    function AddRow(const AName, AValue: string; const AHint: string = ''): THwRow;
    property RowCount: Integer read GetRowCount;
    property Rows[Index: Integer]: THwRow read GetRow; default;
  end;

  THwSection = class
  private
    FGroups: TList;
    function GetGroupCount: Integer;
    function GetGroup(Index: Integer): THwGroup;
  public
    Key: string;
    Title: string;
    Subtitle: string;
    constructor Create(const AKey, ATitle, ASubtitle: string);
    destructor Destroy; override;
    function AddGroup(const AName: string): THwGroup;
    function InsertGroup(Index: Integer; const AName: string): THwGroup;
    procedure DeleteGroup(Index: Integer);
    property GroupCount: Integer read GetGroupCount;
    property Groups[Index: Integer]: THwGroup read GetGroup; default;
  end;

  THwSnapshot = class
  public
    Sections: TList;          // THwSection，固定顺序
    PhysicalNics: TStringList;// 物理网卡描述，用于实时速率过滤
    BuiltAt: TDateTime;
    CollectMs: Integer;
    TotalRows: Integer;
    ErrorText: string;

    { 概览页使用的摘要字段 }
    OsCaption: string;
    MachineName: string;
    BoardName: string;
    BiosText: string;
    CpuName: string;
    CpuSockets: Integer;
    CpuCores: Integer;
    CpuThreads: Integer;
    CpuMaxMHz: Integer;
    MemTotalMB: Int64;
    MemModules: Integer;
    GpuName: string;
    GpuVramMB: Int64;
    DiskCount: Integer;
    DiskTotalBytes: Int64;
    DiskSsdCount: Integer;
    DiskHddCount: Integer;
    VolumeCount: Integer;
    VolumeTotalBytes: Int64;
    VolumeUsedBytes: Int64;
    NetPhysicalCount: Integer;
    PrimaryNic: string;
    PrimaryNicDesc: string;
    PrimaryNicMbps: Int64;
    HasBattery: Boolean;
    BatteryPct: Integer;
    HasCpuTemp: Boolean;
    CpuTempC: Double;
    HasDiskTemp: Boolean;
    DiskTempC: Double;

    constructor Create;
    destructor Destroy; override;
    function AddSection(const AKey, ATitle, ASubtitle: string): THwSection;
    function FindSection(const AKey: string): THwSection;
    function CountRows: Integer;
  end;

  THwLive = class
  public
    CpuUsage: Integer;         // -1 表示尚未采样
    MemUsage: Integer;
    MemTotalMB: Int64;
    MemAvailMB: Int64;
    CpuCurMHz: Integer;
    CpuMaxMHz: Integer;

    GpuValid: Boolean;
    GpuUsage: Integer;         // -1 表示不可用
    GpuMemUsedMB: Int64;       // -1 表示不可用

    NetUpBps: Int64;
    NetDownBps: Int64;

    DiskPerfValid: Boolean;
    DiskReadBps: Int64;
    DiskWriteBps: Int64;

    HasCpuTemp: Boolean;
    CpuTempC: Double;
    HasGpuTemp: Boolean;
    GpuTempC: Double;
    HasDiskTemp: Boolean;
    DiskTempC: Double;
    BatPresent: Boolean;
    BatPct: Integer;

    UpdatedAt: TDateTime;
    constructor Create;
    procedure PrepareForSnapshot(Snap: THwSnapshot);
  end;

{ 数值格式化 }
function FormatBytes(Bytes: Int64): string;
function FormatSpeed(Bps: Int64): string;
function FormatLinkSpeed(Mbps: Int64): string;
function FormatMHz(MHz: Integer): string;
function FormatUptimeSec(Sec: Int64): string;
function ClampInt(V, MinV, MaxV: Integer): Integer;

{ 完整文本报告 }
function BuildReport(Snap: THwSnapshot; Live: THwLive; const Alias: string): string;

implementation

{ ------------------------------ THwGroup ------------------------------ }

constructor THwGroup.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
  FRows := TList.Create;
end;

destructor THwGroup.Destroy;
var
  i: Integer;
begin
  for i := 0 to FRows.Count - 1 do
    THwRow(FRows[i]).Free;
  FRows.Free;
  inherited Destroy;
end;

function THwGroup.AddRow(const AName, AValue: string; const AHint: string = ''): THwRow;
begin
  Result := THwRow.Create;
  Result.Name := AName;
  Result.Value := AValue;
  Result.Hint := AHint;
  FRows.Add(Result);
end;

function THwGroup.GetRowCount: Integer;
begin
  Result := FRows.Count;
end;

function THwGroup.GetRow(Index: Integer): THwRow;
begin
  Result := THwRow(FRows[Index]);
end;

{ ----------------------------- THwSection ----------------------------- }

constructor THwSection.Create(const AKey, ATitle, ASubtitle: string);
begin
  inherited Create;
  Key := AKey;
  Title := ATitle;
  Subtitle := ASubtitle;
  FGroups := TList.Create;
end;

destructor THwSection.Destroy;
var
  i: Integer;
begin
  for i := 0 to FGroups.Count - 1 do
    THwGroup(FGroups[i]).Free;
  FGroups.Free;
  inherited Destroy;
end;

function THwSection.AddGroup(const AName: string): THwGroup;
begin
  Result := THwGroup.Create(AName);
  FGroups.Add(Result);
end;

function THwSection.InsertGroup(Index: Integer; const AName: string): THwGroup;
begin
  Result := THwGroup.Create(AName);
  if Index < 0 then Index := 0;
  if Index > FGroups.Count then Index := FGroups.Count;
  FGroups.Insert(Index, Result);
end;

procedure THwSection.DeleteGroup(Index: Integer);
begin
  if (Index >= 0) and (Index < FGroups.Count) then
  begin
    THwGroup(FGroups[Index]).Free;
    FGroups.Delete(Index);
  end;
end;

function THwSection.GetGroupCount: Integer;
begin
  Result := FGroups.Count;
end;

function THwSection.GetGroup(Index: Integer): THwGroup;
begin
  Result := THwGroup(FGroups[Index]);
end;

{ ---------------------------- THwSnapshot ----------------------------- }

constructor THwSnapshot.Create;
begin
  inherited Create;
  Sections := TList.Create;
  PhysicalNics := TStringList.Create;
  PhysicalNics.CaseSensitive := False;
  BuiltAt := Now;
  BatteryPct := -1;
end;

destructor THwSnapshot.Destroy;
var
  i: Integer;
begin
  for i := 0 to Sections.Count - 1 do
    THwSection(Sections[i]).Free;
  Sections.Free;
  PhysicalNics.Free;
  inherited Destroy;
end;

function THwSnapshot.AddSection(const AKey, ATitle, ASubtitle: string): THwSection;
begin
  Result := THwSection.Create(AKey, ATitle, ASubtitle);
  Sections.Add(Result);
end;

function THwSnapshot.FindSection(const AKey: string): THwSection;
var
  i: Integer;
  S: THwSection;
begin
  Result := nil;
  for i := 0 to Sections.Count - 1 do
  begin
    S := THwSection(Sections[i]);
    if SameText(S.Key, AKey) then
    begin
      Result := S;
      Exit;
    end;
  end;
end;

function THwSnapshot.CountRows: Integer;
var
  i, j: Integer;
begin
  Result := 0;
  for i := 0 to Sections.Count - 1 do
    with THwSection(Sections[i]) do
      for j := 0 to GroupCount - 1 do
        Inc(Result, Groups[j].RowCount);
  TotalRows := Result;
end;

{ ------------------------------ THwLive ------------------------------- }

constructor THwLive.Create;
begin
  inherited Create;
  CpuUsage := -1;
  MemUsage := 0;
  GpuUsage := -1;
  GpuMemUsedMB := -1;
  PrepareForSnapshot(nil);
  UpdatedAt := Now;
end;

procedure THwLive.PrepareForSnapshot(Snap: THwSnapshot);
begin
  if Snap = nil then
  begin
    CpuUsage := -1;
    GpuValid := False;
    GpuUsage := -1;
    GpuMemUsedMB := -1;
    HasCpuTemp := False;
    CpuTempC := -1;
    HasGpuTemp := False;
    GpuTempC := -1;
    HasDiskTemp := False;
    DiskTempC := -1;
    BatPresent := False;
    BatPct := -1;
    Exit;
  end;
  HasCpuTemp := Snap.HasCpuTemp;
  CpuTempC := Snap.CpuTempC;
  HasDiskTemp := Snap.HasDiskTemp;
  DiskTempC := Snap.DiskTempC;
  HasGpuTemp := False;
  GpuTempC := -1;
  BatPresent := Snap.HasBattery;
  BatPct := Snap.BatteryPct;
  CpuMaxMHz := Snap.CpuMaxMHz;
  if not GpuValid then
  begin
    GpuUsage := -1;
    GpuMemUsedMB := -1;
  end;
end;

{ ---------------------------- 格式化工具 ------------------------------ }

function ClampInt(V, MinV, MaxV: Integer): Integer;
begin
  if V < MinV then Result := MinV
  else if V > MaxV then Result := MaxV
  else Result := V;
end;

function FormatBytes(Bytes: Int64): string;
const
  KB = Int64(1024);
  MB = KB * 1024;
  GB = MB * 1024;
  TB = GB * 1024;
begin
  if Bytes < 0 then
  begin
    Result := '未知';
    Exit;
  end;
  if Bytes < KB then
    Result := Format('%d B', [Bytes])
  else if Bytes < MB then
    Result := Format('%.1f KB', [Bytes / KB])
  else if Bytes < GB then
    Result := Format('%.1f MB', [Bytes / MB])
  else if Bytes < TB then
    Result := Format('%.2f GB', [Bytes / GB])
  else
    Result := Format('%.2f TB', [Bytes / TB]);
end;

function FormatSpeed(Bps: Int64): string;
begin
  if Bps < 0 then Bps := 0;
  if Bps < 1024 then
    Result := Format('%d B/s', [Bps])
  else if Bps < 1024 * 1024 then
    Result := Format('%.1f KB/s', [Bps / 1024])
  else
    Result := Format('%.2f MB/s', [Bps / (1024 * 1024)]);
end;

function FormatLinkSpeed(Mbps: Int64): string;
begin
  if Mbps <= 0 then
    Result := '未报告'
  else if Mbps >= 1000 then
    Result := Format('%.1f Gbps', [Mbps / 1000])
  else
    Result := Format('%d Mbps', [Mbps]);
end;

function FormatMHz(MHz: Integer): string;
begin
  if MHz <= 0 then
    Result := '未知'
  else if MHz >= 1000 then
    Result := Format('%d MHz (%.2f GHz)', [MHz, MHz / 1000])
  else
    Result := Format('%d MHz', [MHz]);
end;

function FormatUptimeSec(Sec: Int64): string;
var
  D, H, M, S: Int64;
begin
  if Sec < 0 then Sec := 0;
  D := Sec div 86400;
  Sec := Sec mod 86400;
  H := Sec div 3600;
  Sec := Sec mod 3600;
  M := Sec div 60;
  S := Sec mod 60;
  if D > 0 then
    Result := Format('%d 天 %d 小时 %d 分', [D, H, M])
  else if H > 0 then
    Result := Format('%d 小时 %d 分 %d 秒', [H, M, S])
  else
    Result := Format('%d 分 %d 秒', [M, S]);
end;

{ ---------------------------- 报告生成 -------------------------------- }

function BuildReport(Snap: THwSnapshot; Live: THwLive; const Alias: string): string;
var
  L: TStringList;
  i, j, k: Integer;
  Sec: THwSection;
  Grp: THwGroup;
  R: THwRow;
  Tmp: string;
begin
  L := TStringList.Create;
  try
    L.Add('================================================================');
    L.Add(' ' + AppName + ' HardwareInfo v' + AppVersion + ' - 完整硬件档案');
    L.Add('================================================================');
    L.Add('生成时间 : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
    if Alias <> '' then
      L.Add('设备别名 : ' + Alias);
    if Snap <> nil then
    begin
      if Snap.MachineName <> '' then L.Add('计算机名 : ' + Snap.MachineName);
      if Snap.OsCaption <> '' then L.Add('操作系统 : ' + Snap.OsCaption);
      L.Add('采集时间 : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Snap.BuiltAt)
        + Format(' (耗时 %d ms)', [Snap.CollectMs]));
      L.Add(Format('信息条目 : %d 项，共 %d 个分类', [Snap.TotalRows, Snap.Sections.Count]));
      if Snap.ErrorText <> '' then
        L.Add('采集告警 : ' + Snap.ErrorText);
    end;
    L.Add('');

    if Live <> nil then
    begin
      L.Add('[实时指标快照]');
      if Live.CpuUsage >= 0 then
        Tmp := Format('%d%%', [Live.CpuUsage])
      else
        Tmp := '采样中';
      if Live.CpuCurMHz > 0 then
        Tmp := Tmp + Format(' (当前频率 %s)', [FormatMHz(Live.CpuCurMHz)]);
      L.Add('  CPU 使用率 : ' + Tmp);
      if Live.MemUsage >= 0 then
        L.Add(Format('  内存使用率 : %d%% (已用 %s / 总计 %s)', [Live.MemUsage,
          FormatBytes((Live.MemTotalMB - Live.MemAvailMB) * 1024 * 1024),
          FormatBytes(Live.MemTotalMB * 1024 * 1024)]));
      if Live.GpuValid and (Live.GpuUsage >= 0) then
      begin
        Tmp := Format('%d%%', [Live.GpuUsage]);
        if Live.GpuMemUsedMB >= 0 then
        begin
          if (Snap <> nil) and (Snap.GpuVramMB > 0) then
            Tmp := Tmp + Format(' (显存 %s / %s)', [FormatBytes(Live.GpuMemUsedMB * 1024 * 1024),
              FormatBytes(Snap.GpuVramMB * 1024 * 1024)])
          else
            Tmp := Tmp + Format(' (显存 %s)', [FormatBytes(Live.GpuMemUsedMB * 1024 * 1024)]);
        end;
        L.Add('  GPU 负载   : ' + Tmp);
      end
      else
        L.Add('  GPU 负载   : 不可用（Windows GPU 性能计数器未返回数据）');
      if Live.DiskPerfValid then
        L.Add('  磁盘读写   : 读取 ' + FormatSpeed(Live.DiskReadBps) + ' | 写入 ' + FormatSpeed(Live.DiskWriteBps))
      else
        L.Add('  磁盘读写   : 不可用');
      L.Add('  网络吞吐   : 下行 ' + FormatSpeed(Live.NetDownBps) + ' | 上行 ' + FormatSpeed(Live.NetUpBps));
      Tmp := '  CPU ';
      if Live.HasCpuTemp then Tmp := Tmp + Format('%.1f°C', [Live.CpuTempC]) else Tmp := Tmp + '不可用';
      Tmp := Tmp + ' | GPU ';
      if Live.HasGpuTemp then Tmp := Tmp + Format('%.1f°C', [Live.GpuTempC]) else Tmp := Tmp + '不可用';
      Tmp := Tmp + ' | 磁盘 ';
      if Live.HasDiskTemp then Tmp := Tmp + Format('%.1f°C', [Live.DiskTempC]) else Tmp := Tmp + '不可用';
      L.Add('  温度传感器 :' + Tmp);
      if Live.BatPresent then
        L.Add(Format('  电池状态   : %d%%', [Live.BatPct]))
      else
        L.Add('  电池状态   : 未检测到电池');
      L.Add('');
    end;

    if Snap <> nil then
    begin
      for i := 0 to Snap.Sections.Count - 1 do
      begin
        Sec := Snap.Sections[i];
        L.Add('[' + Sec.Title + ']');
        if Sec.Subtitle <> '' then
          L.Add('  说明: ' + Sec.Subtitle);
        for j := 0 to Sec.GroupCount - 1 do
        begin
          Grp := Sec[j];
          L.Add('  -- ' + Grp.Name + ' --');
          for k := 0 to Grp.RowCount - 1 do
          begin
            R := Grp[k];
            if Trim(R.Value) = '' then
              L.Add('    ' + R.Name + ': -')
            else
              L.Add('    ' + R.Name + ': ' + R.Value);
          end;
        end;
        L.Add('');
      end;
    end;
    L.Add('----------------------------------------------------------------');
    L.Add('提示: 标为“不可用”的项目通常由固件未公开、非管理员权限或平台限制导致；');
    L.Add('      本工具不加载内核驱动、不安装第三方运行库，所有采集均在本地完成。');
    L.Add('----------------------------------------------------------------');
    Result := L.Text;
  finally
    L.Free;
  end;
end;

end.
