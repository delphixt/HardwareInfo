unit uHwCollect;

{ 硬件信息采集与轻量实时性能采样。
  - 完整硬件档案：后台线程通过 WMI 一次性枚举，结果封装为 THwSnapshot。
  - 实时指标：GetSystemTimes / GlobalMemoryStatusEx / GetIfTable / PDH / GetSystemPowerStatus。
  - GPU 负载：后台线程按需读取 Windows GPU 性能计数器。
  仅依赖系统组件（WMI、kernel32、iphlpapi、powrprof、pdh），不加载驱动、不引入第三方 DLL。 }

interface

uses
  Windows, SysUtils, Classes, Variants, ComObj, ActiveX, SyncObjs, Messages,
  uHwTypes;

type
  TGpuSample = record
    Valid: Boolean;
    Usage: Integer;
    MemUsedMB: Int64;
  end;

  { 轻量实时采样器：不使用 WMI/COM，纯 API 调用 }
  TLiveSampler = class
  private
    FPrevIdle: Int64;
    FPrevKernel: Int64;
    FPrevUser: Int64;
    FHasCpuBase: Boolean;
    FPrevNetIn: Int64;
    FPrevNetOut: Int64;
    FPrevNetTick: DWORD;
    FHasNetBase: Boolean;
    FPdhQuery: Pointer;
    FPdhRead: Pointer;
    FPdhWrite: Pointer;
    FHasPdh: Boolean;
    FNicNames: TStringList;
    procedure InitPdh;
    procedure ClosePdh;
    function NicAllowed(const Desc: string): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure ResetBase;
    procedure SetPhysicalNics(Names: TStringList);
    procedure Sample(Live: THwLive);
  end;

  { 单后台采集线程：串行执行 WMI 任务并通过窗口消息返回结果 }
  THwWorker = class(TThread)
  private
    FWnd: HWND;
    FEvent: TEvent;
    FLock: TCriticalSection;
    FPendingFull: Boolean;
    FPendingGpu: Boolean;
    FFullResult: THwSnapshot;
    FGpuSample: TGpuSample;
    FHasGpuSample: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(AWnd: HWND);
    destructor Destroy; override;
    procedure RequestFull;
    procedure RequestGpu;
    function TakeFull: THwSnapshot;
    function TakeGpu(out Sample: TGpuSample): Boolean;
    procedure Shutdown;
  end;

{ 在当前线程（需已初始化 COM）同步采集完整硬件快照 }
function CollectSnapshot: THwSnapshot;
{ 采集一次 GPU 负载与显存占用（需已初始化 COM） }
function CollectGpuSample: TGpuSample;

var
  CollectTimings: string; { 各采集阶段耗时，格式 name=ms; 供诊断与验证 }

implementation

uses
  Math, StrUtils;

{ ============================ 系统 API 声明 ============================ }

type
  TMemoryStatusEx = record
    dwLength: DWORD;
    dwMemoryLoad: DWORD;
    ullTotalPhys: Int64;
    ullAvailPhys: Int64;
    ullTotalPageFile: Int64;
    ullAvailPageFile: Int64;
    ullTotalVirtual: Int64;
    ullAvailVirtual: Int64;
    ullAvailExtendedVirtual: Int64;
  end;

  TSystemPowerStatus = record
    ACLineStatus: Byte;
    BatteryFlag: Byte;
    BatteryLifePercent: Byte;
    SystemStatusFlag: Byte;
    BatteryLifeTime: DWORD;
    BatteryFullLifeTime: DWORD;
  end;

  TProcessorPowerInformation = record
    Number: DWORD;
    MaxMhz: DWORD;
    CurrentMhz: DWORD;
    MhzLimit: DWORD;
    MaxIdleState: DWORD;
    CurrentIdleState: DWORD;
  end;
  TProcessorPowerInformationArray = array[0..127] of TProcessorPowerInformation;
  PProcessorPowerInformationArray = ^TProcessorPowerInformationArray;

  TMIB_IFROW = record
    wszName: array[0..255] of WideChar;
    dwIndex: DWORD;
    dwType: DWORD;
    dwMtu: DWORD;
    dwSpeed: DWORD;
    dwPhysAddrLen: DWORD;
    bPhysAddr: array[0..7] of Byte;
    dwAdminStatus: DWORD;
    dwOperStatus: DWORD;
    dwLastChange: DWORD;
    dwInOctets: DWORD;
    dwInUcastPkts: DWORD;
    dwInNUcastPkts: DWORD;
    dwInDiscards: DWORD;
    dwInErrors: DWORD;
    dwInUnknownProtos: DWORD;
    dwOutOctets: DWORD;
    dwOutUcastPkts: DWORD;
    dwOutNUcastPkts: DWORD;
    dwOutDiscards: DWORD;
    dwOutErrors: DWORD;
    dwOutQLen: DWORD;
    dwDescrLen: DWORD;
    bDescr: array[0..255] of AnsiChar;
  end;
  PMIB_IFROW = ^TMIB_IFROW;

  TMIB_IFTABLE = record
    dwNumEntries: DWORD;
    table: array[0..0] of TMIB_IFROW;
  end;
  PMIB_IFTABLE = ^TMIB_IFTABLE;

  PDH_HQUERY = Pointer;
  PDH_HCOUNTER = Pointer;
  TPDH_FMT_COUNTERVALUE = record
    CStatus: DWORD;
    doubleValue: Double;
  end;
  TPDH_FMT_COUNTERVALUE_ITEM_A = record
    szName: PAnsiChar;
    FmtValue: TPDH_FMT_COUNTERVALUE;
  end;
  PPDH_FMT_COUNTERVALUE_ITEM_A = ^TPDH_FMT_COUNTERVALUE_ITEM_A;

function GlobalMemoryStatusEx(var lpBuffer: TMemoryStatusEx): BOOL; stdcall;
  external 'kernel32.dll' name 'GlobalMemoryStatusEx';
function GetSystemTimes(lpIdleTime, lpKernelTime, lpUserTime: PFileTime): BOOL; stdcall;
  external 'kernel32.dll' name 'GetSystemTimes';
function GetSystemPowerStatus(var lpSystemPowerStatus: TSystemPowerStatus): BOOL; stdcall;
  external 'kernel32.dll' name 'GetSystemPowerStatus';
function IsUserAnAdmin: BOOL; stdcall;
  external 'shell32.dll' name 'IsUserAnAdmin';
function GetIfTable(pIfTable: PMIB_IFTABLE; var pdwSize: DWORD; bOrder: BOOL): DWORD; stdcall;
  external 'iphlpapi.dll' name 'GetIfTable';
function CallNtPowerInformation(InfoLevel: Integer; InputBuffer: Pointer; InputLength: DWORD;
  OutputBuffer: Pointer; OutputLength: DWORD): Longint; stdcall;
  external 'powrprof.dll' name 'CallNtPowerInformation';

function PdhOpenQueryA(szDataSource: PAnsiChar; dwUserData: DWORD;
  var phQuery: PDH_HQUERY): DWORD; stdcall; external 'pdh.dll' name 'PdhOpenQueryA';
function PdhAddEnglishCounterA(hQuery: PDH_HQUERY; szFullCounterPath: PAnsiChar;
  dwUserData: DWORD; var phCounter: PDH_HCOUNTER): DWORD; stdcall;
  external 'pdh.dll' name 'PdhAddEnglishCounterA';
function PdhCollectQueryData(hQuery: PDH_HQUERY): DWORD; stdcall;
  external 'pdh.dll' name 'PdhCollectQueryData';
function PdhGetFormattedCounterValue(hCounter: PDH_HCOUNTER; dwFormat: DWORD;
  lpdwType: PDWORD; pValue: Pointer): DWORD; stdcall;
  external 'pdh.dll' name 'PdhGetFormattedCounterValue';
function PdhGetFormattedCounterArrayA(hCounter: PDH_HCOUNTER; dwFormat: DWORD;
  var lpdwBufferSize: DWORD; var lpdwItemCount: DWORD; ItemBuffer: Pointer): DWORD; stdcall;
  external 'pdh.dll' name 'PdhGetFormattedCounterArrayA';
function PdhCloseQuery(hQuery: PDH_HQUERY): DWORD; stdcall;
  external 'pdh.dll' name 'PdhCloseQuery';

const
  PDH_FMT_DOUBLE = $00000200;
  PDH_FMT_NOCAP100 = $00008000;

function FileTimeToInt64(const FT: TFileTime): Int64;
begin
  Result := (Int64(FT.dwHighDateTime) shl 32) or Int64(FT.dwLowDateTime);
end;

function IfRowDesc(const Row: TMIB_IFROW): string;
begin
  Result := StrPas(PAnsiChar(@Row.bDescr[0]));
end;

function IsVirtualIfDesc(const S: string): Boolean;
const
  Bad: array[0..34] of string = (
    'lightweight filter', 'qos packet scheduler', '-wfp', 'native mac layer',
    'virtual', 'vmware', 'hyper-v', 'vethernet', 'loopback', 'teredo',
    'isatap', 'tunnel', 'wintun', 'npcap', 'pseudo', 'bluetooth',
    'wan miniport', 'kernel debug', 'tap-windows', 'tap adapter', 'vpn',
    'wireguard', 'zerotier', 'tailscale', 'virtualbox', 'hamachi', 'openvpn',
    'sangfor', 'easyconnect', 'clash', 'meta', 'mihomo', 'usb ethernet',
    'remote ndis', 'rndis');
var
  i: Integer;
begin
  Result := True;
  for i := Low(Bad) to High(Bad) do
    if AnsiContainsText(S, Bad[i]) then
      Exit;
  Result := False;
end;

{ ============================ 实时采样器 ============================== }

constructor TLiveSampler.Create;
begin
  inherited Create;
  FNicNames := TStringList.Create;
  FNicNames.CaseSensitive := False;
  FPdhQuery := nil;
  FPdhRead := nil;
  FPdhWrite := nil;
  FHasPdh := False;
  InitPdh;
  ResetBase;
end;

destructor TLiveSampler.Destroy;
begin
  ClosePdh;
  FNicNames.Free;
  inherited Destroy;
end;

procedure TLiveSampler.InitPdh;
begin
  FHasPdh := False;
  try
    if PdhOpenQueryA(nil, 0, PDH_HQUERY(FPdhQuery)) <> 0 then
      Exit;
    if PdhAddEnglishCounterA(PDH_HQUERY(FPdhQuery), '\PhysicalDisk(_Total)\Disk Read Bytes/sec',
      0, PDH_HCOUNTER(FPdhRead)) <> 0 then
    begin
      ClosePdh;
      Exit;
    end;
    if PdhAddEnglishCounterA(PDH_HQUERY(FPdhQuery), '\PhysicalDisk(_Total)\Disk Write Bytes/sec',
      0, PDH_HCOUNTER(FPdhWrite)) <> 0 then
    begin
      ClosePdh;
      Exit;
    end;
    PdhCollectQueryData(PDH_HQUERY(FPdhQuery));
    FHasPdh := True;
  except
    FHasPdh := False;
    ClosePdh;
  end;
end;

procedure TLiveSampler.ClosePdh;
begin
  if FPdhQuery <> nil then
  begin
    try
      PdhCloseQuery(PDH_HQUERY(FPdhQuery));
    except
    end;
    FPdhQuery := nil;
    FPdhRead := nil;
    FPdhWrite := nil;
  end;
  FHasPdh := False;
end;

procedure TLiveSampler.ResetBase;
begin
  FHasCpuBase := False;
  FHasNetBase := False;
  FPrevIdle := 0;
  FPrevKernel := 0;
  FPrevUser := 0;
  FPrevNetIn := 0;
  FPrevNetOut := 0;
  FPrevNetTick := GetTickCount;
end;

procedure TLiveSampler.SetPhysicalNics(Names: TStringList);
begin
  FNicNames.Assign(Names);
  FPrevNetTick := GetTickCount;
  FHasNetBase := False;
end;

function TLiveSampler.NicAllowed(const Desc: string): Boolean;
var
  i: Integer;
begin
  if IsVirtualIfDesc(Desc) then
  begin
    Result := False;
    Exit;
  end;
  { 已知物理网卡白名单优先；清单为空时退化为“排除虚拟适配器” }
  if FNicNames.Count > 0 then
  begin
    Result := False;
    for i := 0 to FNicNames.Count - 1 do
      if (Trim(FNicNames[i]) <> '') and
         (AnsiContainsText(Desc, Trim(FNicNames[i])) or AnsiContainsText(Trim(FNicNames[i]), Desc)) then
      begin
        Result := True;
        Exit;
      end;
  end
  else
    Result := True;
end;

procedure TLiveSampler.Sample(Live: THwLive);
var
  M: TMemoryStatusEx;
  ST: TSystemPowerStatus;
  Idle, Ker, Usr: TFileTime;
  IdleV, KerV, UsrV: Int64;
  dIdle, dTot: Int64;
  PBuf: PProcessorPowerInformationArray;
  BufSize: DWORD;
  Cnt, i, nValid: Integer;
  SumCur, SumMax: Int64;
  BufSizeIf: DWORD;
  PIf: PMIB_IFTABLE;
  j: Integer;
  Desc: string;
  CurIn, CurOut: Int64;
  Elapsed: DWORD;
  Val: TPDH_FMT_COUNTERVALUE;
  R: DWORD;
begin
  if Live = nil then Exit;

  { CPU 使用率：GetSystemTimes 相邻两次差值 }
  if GetSystemTimes(@Idle, @Ker, @Usr) then
  begin
    IdleV := FileTimeToInt64(Idle);
    KerV := FileTimeToInt64(Ker);
    UsrV := FileTimeToInt64(Usr);
    if FHasCpuBase then
    begin
      dIdle := IdleV - FPrevIdle;
      dTot := (KerV - FPrevKernel) + (UsrV - FPrevUser);
      if dTot > 0 then
        Live.CpuUsage := ClampInt(Round((dTot - dIdle) * 100 / dTot), 0, 100)
      else
        Live.CpuUsage := 0;
    end;
    FPrevIdle := IdleV;
    FPrevKernel := KerV;
    FPrevUser := UsrV;
    FHasCpuBase := True;
  end;

  { 内存使用率与容量 }
  M.dwLength := SizeOf(M);
  if GlobalMemoryStatusEx(M) then
  begin
    Live.MemTotalMB := M.ullTotalPhys div (1024 * 1024);
    Live.MemAvailMB := M.ullAvailPhys div (1024 * 1024);
    Live.MemUsage := M.dwMemoryLoad;
  end;

  { 电池：GetSystemPowerStatus }
  ZeroMemory(@ST, SizeOf(ST));
  if GetSystemPowerStatus(ST) then
  begin
    if (ST.BatteryFlag and $80) = 0 then
    begin
      Live.BatPresent := True;
      if ST.BatteryLifePercent <= 100 then
        Live.BatPct := ST.BatteryLifePercent
      else
        Live.BatPct := -1;
    end
    else
    begin
      Live.BatPresent := False;
      Live.BatPct := -1;
    end;
  end;

  { 当前 CPU 频率：CallNtPowerInformation(ProcessorInformation) }
  BufSize := SizeOf(TProcessorPowerInformationArray);
  GetMem(PBuf, BufSize);
  try
    ZeroMemory(PBuf, BufSize);
    if CallNtPowerInformation(11, nil, 0, PBuf, BufSize) = 0 then
    begin
      Cnt := BufSize div SizeOf(TProcessorPowerInformation);
      if Cnt > 128 then Cnt := 128;
      SumCur := 0;
      SumMax := 0;
      nValid := 0;
      for i := 0 to Cnt - 1 do
        if PBuf^[i].MaxMhz > 0 then
        begin
          Inc(SumCur, PBuf^[i].CurrentMhz);
          Inc(SumMax, PBuf^[i].MaxMhz);
          Inc(nValid);
        end;
      if nValid > 0 then
      begin
        Live.CpuCurMHz := SumCur div nValid;
        if SumMax > 0 then
          Live.CpuMaxMHz := SumMax div nValid;
      end;
    end;
  finally
    FreeMem(PBuf);
  end;

  { 网络吞吐：GetIfTable，仅统计启用的物理网卡 }
  BufSizeIf := 0;
  PIf := nil;
  if GetIfTable(nil, BufSizeIf, False) = ERROR_INSUFFICIENT_BUFFER then
  begin
    if BufSizeIf > 0 then
    begin
      GetMem(PIf, BufSizeIf);
      try
        if GetIfTable(PIf, BufSizeIf, False) = NO_ERROR then
        begin
          CurIn := 0;
          CurOut := 0;
          for j := 0 to Integer(PIf^.dwNumEntries) - 1 do
          begin
            if PIf^.table[j].dwOperStatus = 1 then
            begin
              Desc := IfRowDesc(PIf^.table[j]);
              if NicAllowed(Desc) then
              begin
                Inc(CurIn, PIf^.table[j].dwInOctets);
                Inc(CurOut, PIf^.table[j].dwOutOctets);
              end;
            end;
          end;
          Elapsed := GetTickCount - FPrevNetTick;
          if FHasNetBase and (Elapsed > 0) then
          begin
            if CurIn >= FPrevNetIn then
              Live.NetDownBps := (CurIn - FPrevNetIn) * 1000 div Elapsed
            else
              Live.NetDownBps := 0;
            if CurOut >= FPrevNetOut then
              Live.NetUpBps := (CurOut - FPrevNetOut) * 1000 div Elapsed
            else
              Live.NetUpBps := 0;
          end;
          FPrevNetIn := CurIn;
          FPrevNetOut := CurOut;
          FPrevNetTick := GetTickCount;
          FHasNetBase := True;
        end;
      finally
        FreeMem(PIf);
      end;
    end;
  end;

  { 磁盘吞吐：PDH PhysicalDisk(_Total) 读/写字节每秒 }
  if FHasPdh then
  begin
    R := PdhCollectQueryData(PDH_HQUERY(FPdhQuery));
    if R = 0 then
    begin
      R := PdhGetFormattedCounterValue(PDH_HCOUNTER(FPdhRead), PDH_FMT_DOUBLE, nil, @Val);
      if R = 0 then
      begin
        if Val.doubleValue < 0 then Val.doubleValue := 0;
        Live.DiskReadBps := Round(Val.doubleValue);
        R := PdhGetFormattedCounterValue(PDH_HCOUNTER(FPdhWrite), PDH_FMT_DOUBLE, nil, @Val);
        if R = 0 then
        begin
          if Val.doubleValue < 0 then Val.doubleValue := 0;
          Live.DiskWriteBps := Round(Val.doubleValue);
          Live.DiskPerfValid := True;
        end;
      end;
    end;
  end;

  Live.UpdatedAt := Now;
end;

{ ============================ 后台采集线程 ============================ }

constructor THwWorker.Create(AWnd: HWND);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FWnd := AWnd;
  FEvent := TEvent.Create(nil, False, False, '');
  FLock := TCriticalSection.Create;
  FPendingFull := False;
  FPendingGpu := False;
  FFullResult := nil;
  FHasGpuSample := False;
  Resume;
end;

destructor THwWorker.Destroy;
begin
  Shutdown;
  if FFullResult <> nil then FFullResult.Free;
  FLock.Free;
  FEvent.Free;
  inherited Destroy;
end;

procedure THwWorker.Execute;
var
  DoFull, DoGpu: Boolean;
  Snap: THwSnapshot;
  Gs: TGpuSample;
begin
  CoInitialize(nil);
  try
    while not Terminated do
    begin
      FEvent.WaitFor(500);
      if Terminated then Break;
      DoFull := False;
      DoGpu := False;
      FLock.Enter;
      try
        if FPendingFull then
        begin
          DoFull := True;
          FPendingFull := False;
        end;
        if FPendingGpu then
        begin
          DoGpu := True;
          FPendingGpu := False;
        end;
      finally
        FLock.Leave;
      end;

      if DoFull then
      begin
        Snap := CollectSnapshot;
        FLock.Enter;
        try
          if FFullResult <> nil then FFullResult.Free;
          FFullResult := Snap;
        finally
          FLock.Leave;
        end;
        if (FWnd <> 0) and (not Terminated) then
          PostMessage(FWnd, WM_HW_FULL_READY, 0, 0);
      end;

      if DoGpu then
      begin
        Gs := CollectGpuSample;
        FLock.Enter;
        try
          FGpuSample := Gs;
          FHasGpuSample := True;
        finally
          FLock.Leave;
        end;
        if (FWnd <> 0) and (not Terminated) then
          PostMessage(FWnd, WM_HW_GPU_READY, 0, 0);
      end;
    end;
  finally
    CoUninitialize;
  end;
end;

procedure THwWorker.RequestFull;
begin
  FLock.Enter;
  try
    FPendingFull := True;
  finally
    FLock.Leave;
  end;
  FEvent.SetEvent;
end;

procedure THwWorker.RequestGpu;
begin
  FLock.Enter;
  try
    FPendingGpu := True;
  finally
    FLock.Leave;
  end;
  FEvent.SetEvent;
end;

function THwWorker.TakeFull: THwSnapshot;
begin
  Result := nil;
  FLock.Enter;
  try
    Result := FFullResult;
    FFullResult := nil;
  finally
    FLock.Leave;
  end;
end;

function THwWorker.TakeGpu(out Sample: TGpuSample): Boolean;
begin
  FillChar(Sample, SizeOf(Sample), 0);
  Result := False;
  FLock.Enter;
  try
    if FHasGpuSample then
    begin
      Sample := FGpuSample;
      FHasGpuSample := False;
      Result := True;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure THwWorker.Shutdown;
begin
  if not Terminated then
  begin
    Terminate;
    FEvent.SetEvent;
    WaitFor;
  end;
end;

{ ============================ WMI 辅助层 ============================== }

type
  TWmiConn = class
  public
    Namespace: string;
    Service: OleVariant;
  end;

  TWmi = class
  private
    FLocator: OleVariant;
    FConns: TList;
    function GetService(const Namespace: string): OleVariant;
  public
    constructor Create;
    destructor Destroy; override;
    function Query(const Namespace, WQL: string): OleVariant;
  end;

constructor TWmi.Create;
begin
  inherited Create;
  FConns := TList.Create;
  FLocator := CreateOleObject('WbemScripting.SWbemLocator');
end;

destructor TWmi.Destroy;
var
  i: Integer;
begin
  for i := 0 to FConns.Count - 1 do
  begin
    TWmiConn(FConns[i]).Service := Unassigned;
    TWmiConn(FConns[i]).Free;
  end;
  FConns.Free;
  FLocator := Unassigned;
  inherited Destroy;
end;

function TWmi.GetService(const Namespace: string): OleVariant;
var
  i: Integer;
  C: TWmiConn;
begin
  for i := 0 to FConns.Count - 1 do
  begin
    C := TWmiConn(FConns[i]);
    if SameText(C.Namespace, Namespace) then
    begin
      Result := C.Service;
      Exit;
    end;
  end;
  C := TWmiConn.Create;
  C.Namespace := Namespace;
  C.Service := FLocator.ConnectServer('.', Namespace, '', '');
  FConns.Add(C);
  Result := C.Service;
end;

function TWmi.Query(const Namespace, WQL: string): OleVariant;
begin
  Result := Unassigned;
  try
    Result := GetService(Namespace).ExecQuery(WQL);
  except
    Result := Unassigned;
  end;
end;

function GetResEnum(const Res: OleVariant): IEnumVARIANT;
begin
  Result := nil;
  if VarIsEmpty(Res) or VarIsNull(Res) then Exit;
  try
    Result := IUnknown(Res._NewEnum) as IEnumVARIANT;
  except
    Result := nil;
  end;
end;

function PVal(const Obj: OleVariant; const Prop: string): OleVariant;
begin
  Result := Null;
  try
    Result := Obj.Properties_.Item(Prop).Value;
  except
    Result := Null;
  end;
end;

function PStr(const Obj: OleVariant; const Prop: string): string;
var
  V: OleVariant;
begin
  Result := '';
  V := PVal(Obj, Prop);
  if VarIsNull(V) or VarIsEmpty(V) then Exit;
  try
    if VarIsArray(V) then
      Result := ''
    else
      Result := Trim(VarToStr(V));
  except
    Result := '';
  end;
end;

function VariantToInt64(const V: OleVariant): Int64;
var
  S: string;
  D: Double;
  Code: Integer;
begin
  Result := 0;
  if VarIsNull(V) or VarIsEmpty(V) or VarIsArray(V) then Exit;
  try
    S := Trim(VarToStr(V));
    if S = '' then Exit;
    Val(S, Result, Code);
    if Code <> 0 then
    begin
      Val(S, D, Code);
      if Code = 0 then Result := Trunc(D) else Result := 0;
    end;
  except
    Result := 0;
  end;
end;

function PInt(const Obj: OleVariant; const Prop: string): Int64;
begin
  Result := VariantToInt64(PVal(Obj, Prop));
end;

{ 32 位无符号字段（如 AdapterRAM）在 OLE 自动化中被当作有符号整数返回 }
function PUnsigned32(const Obj: OleVariant; const Prop: string): Int64;
begin
  Result := PInt(Obj, Prop) and $FFFFFFFF;
end;

function PBool(const Obj: OleVariant; const Prop: string; out Value: Boolean): Boolean;
var
  V: OleVariant;
  S: string;
begin
  Result := False;
  Value := False;
  V := PVal(Obj, Prop);
  if VarIsNull(V) or VarIsEmpty(V) then Exit;
  try
    S := Trim(VarToStr(V));
    if SameText(S, 'True') then
    begin
      Value := True;
      Result := True;
    end
    else if SameText(S, 'False') then
    begin
      Value := False;
      Result := True;
    end;
  except
    Result := False;
  end;
end;

function PBoolVal(const Obj: OleVariant; const Prop: string): Boolean;
var
  B: Boolean;
begin
  if PBool(Obj, Prop, B) then
    Result := B
  else
    Result := False;
end;

function IfStr(Cond: Boolean; const ATrue, AFalse: string): string;
begin
  if Cond then Result := ATrue else Result := AFalse;
end;

function WmiDateText(const S: string): string;
var
  Y, Mo, D, H, Mi, Se: Integer;
  DT: TDateTime;
begin
  if Length(S) < 14 then
  begin
    Result := Trim(S);
    Exit;
  end;
  Y := StrToIntDef(Copy(S, 1, 4), 0);
  Mo := StrToIntDef(Copy(S, 5, 2), 0);
  D := StrToIntDef(Copy(S, 7, 2), 0);
  H := StrToIntDef(Copy(S, 9, 2), 0);
  Mi := StrToIntDef(Copy(S, 11, 2), 0);
  Se := StrToIntDef(Copy(S, 13, 2), 0);
  if (Y < 1970) or (Y > 2200) or (Mo < 1) or (Mo > 12) or (D < 1) or (D > 31) then
  begin
    Result := Trim(S);
    Exit;
  end;
  try
    DT := EncodeDate(Y, Mo, D) + EncodeTime(H, Mi, Se, 0);
    if (H = 0) and (Mi = 0) and (Se = 0) then
      Result := FormatDateTime('yyyy-mm-dd', DT)
    else
      Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', DT);
  except
    Result := Trim(S);
  end;
end;

function PDateText(const Obj: OleVariant; const Prop: string): string;
begin
  Result := WmiDateText(PStr(Obj, Prop));
end;

function PDateTime(const Obj: OleVariant; const Prop: string; out DT: TDateTime): Boolean;
var
  S: string;
  Y, Mo, D, H, Mi, Se: Integer;
begin
  Result := False;
  DT := 0;
  S := PStr(Obj, Prop);
  if Length(S) < 14 then Exit;
  Y := StrToIntDef(Copy(S, 1, 4), 0);
  Mo := StrToIntDef(Copy(S, 5, 2), 0);
  D := StrToIntDef(Copy(S, 7, 2), 0);
  H := StrToIntDef(Copy(S, 9, 2), 0);
  Mi := StrToIntDef(Copy(S, 11, 2), 0);
  Se := StrToIntDef(Copy(S, 13, 2), 0);
  if (Y < 1970) or (Y > 2200) or (Mo < 1) or (Mo > 12) or (D < 1) or (D > 31) then Exit;
  try
    DT := EncodeDate(Y, Mo, D) + EncodeTime(H, Mi, Se, 0);
    Result := True;
  except
    Result := False;
  end;
end;

function JoinVariantArray(const V: OleVariant; const Sep: string): string;
var
  i: Integer;
  Item: string;
begin
  Result := '';
  if not VarIsArray(V) then Exit;
  try
    for i := VarArrayLowBound(V, 1) to VarArrayHighBound(V, 1) do
    begin
      if VarIsNull(V[i]) or VarIsEmpty(V[i]) then Continue;
      Item := Trim(VarToStr(V[i]));
      if Item <> '' then
      begin
        if Result <> '' then Result := Result + Sep;
        Result := Result + Item;
      end;
    end;
  except
    Result := '';
  end;
end;

function DecodeU16Array(const V: OleVariant): string;
var
  i: Integer;
  W: Integer;
begin
  Result := '';
  if not VarIsArray(V) then Exit;
  try
    for i := VarArrayLowBound(V, 1) to VarArrayHighBound(V, 1) do
    begin
      W := Integer(VariantToInt64(V[i]));
      if (W > 0) and (W < 128) then
        Result := Result + Chr(W);
    end;
  except
    Result := '';
  end;
  Result := Trim(Result);
end;

function PStrArrayText(const Obj: OleVariant; const Prop: string; const Sep: string): string;
begin
  Result := JoinVariantArray(PVal(Obj, Prop), Sep);
end;

function PU16Text(const Obj: OleVariant; const Prop: string): string;
begin
  Result := DecodeU16Array(PVal(Obj, Prop));
end;

function FirstObject(const Res: OleVariant; out V: OleVariant): Boolean;
var
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
begin
  Result := False;
  V := Unassigned;
  Enum := GetResEnum(Res);
  if Enum = nil then Exit;
  Result := Enum.Next(1, V, Fetched) = S_OK;
end;

function VarToStrSafe(const V: OleVariant): string;
begin
  Result := '';
  if VarIsNull(V) or VarIsEmpty(V) or VarIsArray(V) then Exit;
  try
    Result := Trim(VarToStr(V));
  except
    Result := '';
  end;
end;

{ ============================ 枚举/映射文本 =========================== }

function CpuArchName(Code: Integer): string;
begin
  case Code of
    0: Result := 'x86';
    1: Result := 'MIPS';
    2: Result := 'Alpha';
    3: Result := 'PowerPC';
    5: Result := 'ARM';
    6: Result := 'Itanium (IA-64)';
    9: Result := 'x64 (AMD64 / EM64T)';
    12: Result := 'ARM64';
  else
    Result := Format('未知 (%d)', [Code]);
  end;
end;

function CpuStatusName(Code: Integer): string;
begin
  case Code of
    1: Result := '正常';
    2: Result := '未知';
    3: Result := '已禁用';
    4: Result := '不存在';
    5: Result := '已休眠';
    6: Result := '正在迁移';
    7: Result := '离线';
  else
    Result := Format('状态码 %d', [Code]);
  end;
end;

function MemTypeName(Code: Integer): string;
const
  T: array[0..36] of string = (
    '未知', '其他', 'DRAM', '同步 SDRAM', 'Cache DRAM', 'EDO', 'EDRAM', 'VRAM',
    'SRAM', 'RAM', 'ROM', 'Flash', 'EEPROM', 'FEPROM', 'EPROM', 'CDRAM',
    '3DRAM', 'SDRAM', 'SGRAM', 'RDRAM', 'DDR', 'DDR2', 'DDR2 FB-DIMM', '保留',
    'DDR3', 'FBD2', 'DDR4', 'LPDDR', 'LPDDR2', 'LPDDR3', 'LPDDR4', 'LPDDR4X',
    'DDR5', 'LPDDR5', 'HBM', 'HBM2', 'HBM2E');
begin
  if (Code >= Low(T)) and (Code <= High(T)) then
    Result := T[Code]
  else
    Result := Format('未知 (%d)', [Code]);
end;

function FormFactorName(Code: Integer): string;
begin
  case Code of
    0: Result := '未知';
    1: Result := '其他';
    2: Result := 'SIP';
    3: Result := 'DIP';
    4: Result := 'ZIP';
    5: Result := 'SOJ';
    6: Result := 'Proprietary';
    7: Result := 'SIMM';
    8: Result := 'DIMM';
    9: Result := 'TSOP';
    10: Result := 'PGA';
    11: Result := 'RIMM';
    12: Result := 'SODIMM';
    13: Result := 'SRIMM';
    14: Result := 'SMD';
    15: Result := 'SSMP';
    16: Result := 'QFP';
    17: Result := 'TQFP';
    18: Result := 'SOIC';
    19: Result := 'LCC';
    20: Result := 'PLCC';
    21: Result := 'BGA';
    22: Result := 'FPBGA';
    23: Result := 'LGA';
  else
    Result := Format('未知 (%d)', [Code]);
  end;
end;

function MemArrayUseName(Code: Integer): string;
begin
  case Code of
    3: Result := '系统内存';
    4: Result := '视频内存';
    5: Result := '闪存';
    6: Result := '非易失性 RAM';
    7: Result := '缓存内存';
    8: Result := 'RAM 磁盘';
  else
    Result := Format('其他 (%d)', [Code]);
  end;
end;

function MemoryErrorCorrectionName(Code: Integer): string;
begin
  case Code of
    1: Result := '其他';
    2: Result := '未知';
    3: Result := '无 (None)';
    4: Result := '奇偶校验 (Parity)';
    5: Result := '单比特 ECC';
    6: Result := '多比特 ECC';
    7: Result := 'CRC';
  else
    Result := '未知';
  end;
end;

function BusTypeName(Code: Integer): string;
begin
  case Code of
    1: Result := 'SCSI';
    2: Result := 'ATAPI';
    3: Result := 'ATA';
    4: Result := 'IEEE 1394';
    5: Result := 'SSA';
    6: Result := 'Fibre Channel';
    7: Result := 'USB';
    8: Result := 'RAID';
    9: Result := 'iSCSI';
    10: Result := 'SAS';
    11: Result := 'SATA';
    12: Result := 'SD';
    13: Result := 'MMC';
    14: Result := 'Virtual';
    15: Result := 'File Backed Virtual';
    16: Result := 'Storage Spaces';
    17: Result := 'NVMe';
    18: Result := 'SCM';
    19: Result := 'UFS';
  else
    Result := Format('未知 (%d)', [Code]);
  end;
end;

function MediaTypeName(Code: Integer): string;
begin
  case Code of
    0: Result := '未指定';
    3: Result := 'HDD 机械硬盘';
    4: Result := 'SSD 固态硬盘';
    5: Result := 'SCM 存储级内存';
  else
    Result := Format('未知 (%d)', [Code]);
  end;
end;

function HealthName(Code: Integer): string;
begin
  case Code of
    0: Result := '健康 (Healthy)';
    1: Result := '警告 (Warning)';
    2: Result := '不健康 (Unhealthy)';
    5: Result := '未知 (Unknown)';
  else
    Result := Format('状态码 %d', [Code]);
  end;
end;

function NetConnName(Code: Integer): string;
begin
  case Code of
    0: Result := '未连接';
    1: Result := '正在连接';
    2: Result := '已连接';
    3: Result := '正在断开';
    4: Result := '硬件不存在';
    5: Result := '硬件已禁用';
    6: Result := '硬件故障';
    7: Result := '介质已断开';
    8: Result := '正在身份验证';
    9: Result := '身份验证成功';
    10: Result := '身份验证失败';
    11: Result := '地址无效';
    12: Result := '凭据需要';
  else
    Result := Format('状态码 %d', [Code]);
  end;
end;

function BatteryStatusName(Code: Integer): string;
begin
  case Code of
    1: Result := '其他（由固件定义）';
    2: Result := '未知';
    3: Result := '已充满（接通电源）';
    4: Result := '电量低';
    5: Result := '电量严重不足';
    6: Result := '正在充电';
    7: Result := '正在充电且电量高';
    8: Result := '正在充电且电量低';
    9: Result := '正在充电且电量严重不足';
    10: Result := '未充电';
    11: Result := '部分放电';
  else
    Result := Format('状态码 %d', [Code]);
  end;
end;

function ChassisName(Code: Integer): string;
begin
  case Code of
    1: Result := '其他';
    2: Result := '未知';
    3: Result := '台式机';
    4: Result := '低 Profile 台式机';
    5: Result := 'Pizza Box 台式机';
    6: Result := '迷你塔式';
    7: Result := '塔式';
    8: Result := '便携式';
    9: Result := '笔记本';
    10: Result := 'Notebook';
    11: Result := '手持设备';
    12: Result := '扩展坞';
    13: Result := '一体机 (All in One)';
    14: Result := '亚笔记本';
    15: Result := '节省空间型';
    16: Result := '午餐盒型';
    17: Result := '主服务器机箱';
    18: Result := '扩展机箱';
    19: Result := '子机箱';
    20: Result := '总线扩展机箱';
    21: Result := '外设机箱';
    22: Result := 'RAID 机箱';
    23: Result := '机架式机箱';
    24: Result := '密封机箱';
    30: Result := '平板电脑';
    31: Result := '可翻转平板';
    32: Result := '可拆卸平板';
    35: Result := '迷你主机 (Mini PC)';
  else
    Result := Format('未知 (%d)', [Code]);
  end;
end;

function PcSystemTypeName(Code: Integer): string;
begin
  case Code of
    1: Result := '台式机';
    2: Result := '移动设备（笔记本/平板）';
    3: Result := '工作站';
    4: Result := '企业服务器';
    5: Result := 'SOHO 服务器';
    6: Result := '家用电器 PC';
    7: Result := '性能服务器';
    8: Result := '手写板/平板';
    9: Result := '最高性能';
  else
    Result := '未知';
  end;
end;

function MonitorVendorName(const Code: string): string;
const
  Map: array[0..14, 0..1] of string = (
    ('DEL', 'Dell'), ('SAM', 'Samsung'), ('LGD', 'LG Display'), ('AUO', 'AU Optronics'),
    ('BOE', 'BOE'), ('HWP', 'HP'), ('LEN', 'Lenovo'), ('PHC', 'Philips'),
    ('BNQ', 'BenQ'), ('ACI', 'ASUS'), ('AOC', 'AOC'), ('GSM', 'LG'),
    ('SNY', 'Sony'), ('VSC', 'ViewSonic'), ('CMN', 'Innolux'));
var
  C: string;
  i: Integer;
begin
  C := UpperCase(Trim(Code));
  Result := '';
  for i := Low(Map) to High(Map) do
    if C = Map[i][0] then
    begin
      Result := Map[i][1];
      Break;
    end;
  if Result = '' then
    Result := C
  else if not SameText(Result, C) then
    Result := Result + ' (' + C + ')';
end;

function IsVirtualNetName(const S: string): Boolean;
const
  Bad: array[0..24] of string = (
    'virtual', 'vmware', 'hyper-v', 'vethernet', 'loopback', 'tap-windows',
    'tap adapter', 'vpn', 'wintun', 'wireguard', 'zerotier', 'tailscale',
    'bluetooth', 'wan miniport', 'kernel debug', 'npcap', 'teredo', 'isatap',
    'virtualbox', 'hamachi', 'openvpn', 'sangfor', 'easyconnect', 'meta', 'pseudo');
var
  i: Integer;
begin
  Result := False;
  for i := Low(Bad) to High(Bad) do
    if AnsiContainsText(S, Bad[i]) then
    begin
      Result := True;
      Exit;
    end;
end;

function IsBasicDisplayName(const S: string): Boolean;
begin
  Result := AnsiContainsText(S, 'Basic Display') or AnsiContainsText(S, '基本显示')
    or AnsiContainsText(S, 'Remote Display') or AnsiContainsText(S, '远程显示')
    or AnsiContainsText(S, 'Indirect Display') or AnsiContainsText(S, 'DameWare');
end;

function VideoMemTypeName(Code: Integer): string;
begin
  case Code of
    0: Result := '其他';
    1: Result := '设备专用内存';
    2: Result := '系统内存';
    3: Result := '共享系统内存';
  else
    Result := Format('未知 (%d)', [Code]);
  end;
end;

function VideoArchName(Code: Integer): string;
begin
  case Code of
    0: Result := '其他';
    1: Result := 'VGA';
    2: Result := 'CGA';
    3: Result := 'EGA';
    4: Result := 'VGA+';
    5: Result := 'SVGA';
    6: Result := 'XGA';
    7: Result := 'XGA-2';
    8: Result := '3D 加速';
  else
    Result := Format('未知 (%d)', [Code]);
  end;
end;

{ ============================ 采集辅助 ================================ }

function FindGroup(S: THwSection; const Name: string): THwGroup;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to S.GroupCount - 1 do
    if SameText(S[i].Name, Name) then
    begin
      Result := S[i];
      Exit;
    end;
end;

procedure AddKV(G: THwGroup; const AName, AValue: string);
begin
  if Trim(AValue) <> '' then
    G.AddRow(AName, Trim(AValue));
end;

procedure NoteError(Result: THwSnapshot; const Key, Title: string; E: Exception);
var
  S: THwSection;
  G: THwGroup;
begin
  S := Result.FindSection(Key);
  if S = nil then
    S := Result.AddSection(Key, Title, '该分类在采集时发生异常，已保留其余分类。');
  G := S.AddGroup('采集告警');
  G.AddRow('读取状态', '部分数据读取失败：' + E.Message);
  if Result.ErrorText = '' then
    Result.ErrorText := Title + ': ' + E.Message
  else
    Result.ErrorText := Result.ErrorText + ' | ' + Title + ': ' + E.Message;
end;

{ ============================ 系统信息 ================================ }

procedure BuildSystem(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  S: THwSection;
  G: THwGroup;
  Cap, Ven, Prod, Tmp: string;
  BootDT: TDateTime;
  KB: Int64;
begin
  S := Result.AddSection('system', '系统概览', '操作系统、计算机标识、运行时间与登录信息');
  G := S.AddGroup('操作系统');

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_OperatingSystem');
  if FirstObject(Res, V) then
  begin
    Cap := PStr(V, 'Caption');
    Result.OsCaption := Trim(Cap + ' (' + PStr(V, 'Version') + ')');
    AddKV(G, '操作系统', Cap);
    AddKV(G, '版本号', PStr(V, 'Version') + ' · Build ' + PStr(V, 'BuildNumber'));
    AddKV(G, '系统架构', PStr(V, 'OSArchitecture'));
    Tmp := PStr(V, 'CSDVersion');
    if Tmp <> '' then
      AddKV(G, '服务包', Tmp)
    else
      AddKV(G, '服务包', Format('无 (SP %d.%d)', [PInt(V, 'ServicePackMajorVersion'), PInt(V, 'ServicePackMinorVersion')]));
    AddKV(G, '安装时间', PDateText(V, 'InstallDate'));
    AddKV(G, '上次启动时间', PDateText(V, 'LastBootUpTime'));
    if PDateTime(V, 'LastBootUpTime', BootDT) then
    begin
      KB := Round((Now - BootDT) * 86400);
      AddKV(G, '已运行时间', FormatUptimeSec(KB));
    end;
    AddKV(G, '系统语言', PStrArrayText(V, 'MUILanguages', ', '));
    AddKV(G, '序列号', PStr(V, 'SerialNumber'));
    AddKV(G, '注册用户', PStr(V, 'RegisteredUser'));
    AddKV(G, '组织', PStr(V, 'Organization'));
    AddKV(G, 'Windows 目录', PStr(V, 'WindowsDirectory'));
    AddKV(G, '系统目录', PStr(V, 'SystemDirectory'));
    AddKV(G, '系统盘', PStr(V, 'SystemDrive'));
    AddKV(G, '代码页', PStr(V, 'CodeSet'));

    KB := PInt(V, 'TotalVisibleMemorySize');
    if KB > 0 then
    begin
      Result.MemTotalMB := KB div 1024;
      AddKV(G, '可见物理内存', FormatBytes(KB * 1024));
    end;
    KB := PInt(V, 'FreePhysicalMemory');
    if KB > 0 then
      AddKV(G, '可用物理内存', FormatBytes(KB * 1024));
    KB := PInt(V, 'TotalVirtualMemorySize');
    if KB > 0 then
      AddKV(G, '虚拟内存总量', FormatBytes(KB * 1024));
    KB := PInt(V, 'FreeVirtualMemory');
    if KB > 0 then
      AddKV(G, '可用虚拟内存', FormatBytes(KB * 1024));
    KB := PInt(V, 'SizeStoredInPagingFiles');
    if KB > 0 then
      AddKV(G, '页面文件大小', FormatBytes(KB * 1024));
    AddKV(G, '进程数 / 用户数', Format('%d 个进程 · %d 个用户', [PInt(V, 'NumberOfProcesses'), PInt(V, 'NumberOfUsers')]));
  end
  else
    G.AddRow('状态', 'WMI 未返回 Win32_OperatingSystem 数据');

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_ComputerSystem');
  G := S.AddGroup('计算机');
  if FirstObject(Res, V) then
  begin
    Result.MachineName := PStr(V, 'Name');
    if Result.MachineName = '' then Result.MachineName := PStr(V, 'DNSHostName');
    AddKV(G, '计算机名', PStr(V, 'Name'));
    AddKV(G, '制造商', PStr(V, 'Manufacturer'));
    AddKV(G, '型号', PStr(V, 'Model'));
    AddKV(G, '系统类型', PStr(V, 'SystemType') + ' · ' + PStr(V, 'SystemFamily'));
    AddKV(G, 'PC 类型', PcSystemTypeName(PInt(V, 'PCSystemType')));
    AddKV(G, '域 / 工作组', PStr(V, 'Domain'));
    AddKV(G, '当前登录用户', PStr(V, 'UserName'));
    KB := PInt(V, 'TotalPhysicalMemory');
    if KB > 0 then
      AddKV(G, '物理内存总量', FormatBytes(KB));
    Tmp := PStrArrayText(V, 'OEMStringArray', ' | ');
    if (Tmp <> '') and (Pos('To Be Filled', Tmp) = 0) then
      AddKV(G, 'OEM 信息', Tmp);
    if PBoolVal(V, 'HypervisorPresent') then
      AddKV(G, '虚拟化环境', 'Hypervisor 存在（可能运行于虚拟机或已启用 Hyper-V）');
  end
  else
    G.AddRow('状态', 'WMI 未返回 Win32_ComputerSystem 数据');

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_ComputerSystemProduct');
  G := S.AddGroup('整机标识');
  if FirstObject(Res, V) then
  begin
    Ven := PStr(V, 'Vendor');
    Prod := PStr(V, 'Name');
    AddKV(G, 'Vendor', Ven);
    AddKV(G, '产品名称', Prod);
    AddKV(G, '版本', PStr(V, 'Version'));
    AddKV(G, 'UUID', PStr(V, 'UUID'));
    AddKV(G, '识别号', PStr(V, 'IdentifyingNumber'));
  end
  else
    G.AddRow('状态', 'WMI 未返回 Win32_ComputerSystemProduct 数据');
end;

{ ============================ 主板与固件 ============================== }

procedure BuildBoard(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V, Arr: OleVariant;
  S: THwSection;
  G: THwGroup;
  Manu, Prod, BIOSManu, BIOSVer, BIOSDate: string;
  Cnt, i: Integer;
begin
  S := Result.AddSection('board', '主板与固件', '主板、BIOS/UEFI、机箱与 TPM 信息');
  Manu := '';
  Prod := '';
  BIOSManu := '';
  BIOSVer := '';
  BIOSDate := '';

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_BaseBoard');
  G := S.AddGroup('主板');
  if FirstObject(Res, V) then
  begin
    Manu := PStr(V, 'Manufacturer');
    Prod := PStr(V, 'Product');
    AddKV(G, '制造商', Manu);
    AddKV(G, '型号', Prod);
    AddKV(G, '版本', PStr(V, 'Version'));
    AddKV(G, '序列号', PStr(V, 'SerialNumber'));
    AddKV(G, '标签', PStr(V, 'Tag'));
    if Manu <> '' then
      Result.BoardName := Trim(Manu + ' ' + Prod)
    else
      Result.BoardName := Prod;
  end
  else
    G.AddRow('状态', 'WMI 未返回 Win32_BaseBoard 数据');

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_BIOS');
  G := S.AddGroup('BIOS / UEFI');
  if FirstObject(Res, V) then
  begin
    BIOSManu := PStr(V, 'Manufacturer');
    BIOSVer := PStr(V, 'SMBIOSBIOSVersion');
    if BIOSVer = '' then BIOSVer := PStr(V, 'Version');
    BIOSDate := PDateText(V, 'ReleaseDate');
    AddKV(G, '固件厂商', BIOSManu);
    AddKV(G, '固件版本', BIOSVer);
    AddKV(G, '发布日期', BIOSDate);
    AddKV(G, 'BIOS 版本列表', PStrArrayText(V, 'BIOSVersion', ' | '));
    AddKV(G, 'SMBIOS 版本', Format('%d.%d', [PInt(V, 'SMBIOSMajorVersion'), PInt(V, 'SMBIOSMinorVersion')]));
    if (PInt(V, 'EmbeddedControllerMajorVersion') <> 255) and (PInt(V, 'EmbeddedControllerMajorVersion') > 0) then
      AddKV(G, '嵌入式控制器固件', Format('%d.%d', [PInt(V, 'EmbeddedControllerMajorVersion'), PInt(V, 'EmbeddedControllerMinorVersion')]));
    AddKV(G, '系统 BIOS 版本', Format('%d.%d', [PInt(V, 'SystemBiosMajorVersion'), PInt(V, 'SystemBiosMinorVersion')]));
    AddKV(G, '固件语言', PStrArrayText(V, 'ListOfLanguages', ', '));
    AddKV(G, '序列号', PStr(V, 'SerialNumber'));
    if PBoolVal(V, 'PrimaryBIOS') then
      AddKV(G, '主 BIOS', '是');
    if PBoolVal(V, 'SMBIOSPresent') then
      AddKV(G, 'SMBIOS', '存在');
  end
  else
    G.AddRow('状态', 'WMI 未返回 Win32_BIOS 数据');
  Result.BiosText := Trim(Trim(BIOSManu + ' ' + BIOSVer) + ' · ' + BIOSDate);

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_SystemEnclosure');
  G := S.AddGroup('机箱');
  if FirstObject(Res, V) then
  begin
    Arr := PVal(V, 'ChassisTypes');
    if VarIsArray(Arr) then
    begin
      Cnt := VarArrayHighBound(Arr, 1) - VarArrayLowBound(Arr, 1) + 1;
      for i := 0 to Cnt - 1 do
      begin
        if i = 0 then
          G.AddRow('机箱类型', ChassisName(Integer(VariantToInt64(Arr[VarArrayLowBound(Arr, 1) + i]))));
      end;
    end;
    AddKV(G, '制造商', PStr(V, 'Manufacturer'));
    AddKV(G, '版本', PStr(V, 'Version'));
    AddKV(G, '序列号', PStr(V, 'SerialNumber'));
    AddKV(G, '资产标签', PStr(V, 'SMBIOSAssetTag'));
    AddKV(G, '标签', PStr(V, 'Tag'));
  end
  else
    G.AddRow('状态', 'WMI 未返回 Win32_SystemEnclosure 数据');

  G := S.AddGroup('安全芯片 (TPM)');
  if IsUserAnAdmin then
  begin
    Res := Wmi.Query('root\CIMV2\Security\MicrosoftTpm', 'SELECT * FROM Win32_Tpm');
    if FirstObject(Res, V) then
    begin
      AddKV(G, 'TPM 版本', PStr(V, 'SpecVersion'));
      AddKV(G, '厂商 ID', PStr(V, 'ManufacturerIdTxt'));
      AddKV(G, '已启用', PStr(V, 'IsEnabled_InitialValue'));
      AddKV(G, '已激活', PStr(V, 'IsActivated_InitialValue'));
    end
    else
      G.AddRow('状态', '不可用（本机未启用 TPM 或 WMI 未返回 Win32_Tpm）');
  end
  else
    G.AddRow('状态', '不可用（需要管理员权限；当前未提权，已跳过 TPM 查询）');
end;

{ ============================ 处理器 ================================== }

procedure BuildCpu(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G, GSum: THwGroup;
  N, Sockets, Cores, Threads, MaxMHz: Integer;
  SumL2, SumL3, L2, L3, Arch: Int64;
  Name, Manu, Tmp, ArchFirst: string;
  Volt: Int64;
begin
  S := Result.AddSection('cpu', '处理器', '物理处理器、核心/线程、缓存、指令集与虚拟化特性');
  GSum := S.AddGroup('处理器汇总');
  { 仅选择需要的属性：SELECT * 在此机器上约 2.3 秒，精简列表约 50 毫秒 }
  Res := Wmi.Query('root\CIMV2',
    'SELECT Name,Manufacturer,Description,SocketDesignation,Architecture,AddressWidth,DataWidth,' +
    'NumberOfCores,NumberOfEnabledCore,NumberOfLogicalProcessors,CurrentClockSpeed,MaxClockSpeed,' +
    'ExtClock,L2CacheSize,L3CacheSize,ProcessorId,Revision,Family,CurrentVoltage,CpuStatus,' +
    'VirtualizationFirmwareEnabled,SecondLevelAddressTranslationExtensions,VMMonitorModeExtensions,' +
    'DeviceID,Version,Role FROM Win32_Processor');
  Enum := GetResEnum(Res);
  N := 0;
  Sockets := 0;
  Cores := 0;
  Threads := 0;
  MaxMHz := 0;
  SumL2 := 0;
  SumL3 := 0;
  ArchFirst := '';
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      Inc(Sockets);
      Name := PStr(V, 'Name');
      Manu := PStr(V, 'Manufacturer');
      Arch := PInt(V, 'Architecture');
      if N = 1 then
      begin
        Result.CpuName := Name;
        ArchFirst := CpuArchName(Arch);
      end;
      Inc(Cores, PInt(V, 'NumberOfCores'));
      Inc(Threads, PInt(V, 'NumberOfLogicalProcessors'));
      if PInt(V, 'MaxClockSpeed') > MaxMHz then
        MaxMHz := PInt(V, 'MaxClockSpeed');

      G := S.AddGroup(Format('处理器 %d · %s', [N, PStr(V, 'SocketDesignation')]));
      AddKV(G, '名称', Name);
      AddKV(G, '厂商', Manu);
      AddKV(G, '描述', PStr(V, 'Description'));
      AddKV(G, '插槽', PStr(V, 'SocketDesignation'));
      AddKV(G, '架构', CpuArchName(Arch));
      AddKV(G, '地址宽度 / 数据宽度',
        Format('%d 位 / %d 位', [PInt(V, 'AddressWidth'), PInt(V, 'DataWidth')]));
      AddKV(G, '物理核心数', IntToStr(PInt(V, 'NumberOfCores')));
      AddKV(G, '已启用核心数', IntToStr(PInt(V, 'NumberOfEnabledCore')));
      AddKV(G, '逻辑处理器数', IntToStr(PInt(V, 'NumberOfLogicalProcessors')));
      AddKV(G, '当前主频', FormatMHz(PInt(V, 'CurrentClockSpeed')));
      AddKV(G, '最大主频', FormatMHz(PInt(V, 'MaxClockSpeed')));
      AddKV(G, '外频', Format('%d MHz', [PInt(V, 'ExtClock')]));
      L2 := PInt(V, 'L2CacheSize');
      if L2 > 0 then
      begin
        Inc(SumL2, L2);
        AddKV(G, '二级缓存', Format('%s KB', [FormatFloat('#,##0', L2)]));
      end;
      L3 := PInt(V, 'L3CacheSize');
      if L3 > 0 then
      begin
        Inc(SumL3, L3);
        AddKV(G, '三级缓存', Format('%s KB', [FormatFloat('#,##0', L3)]));
      end;
      AddKV(G, '处理器 ID', PStr(V, 'ProcessorId'));
      AddKV(G, '步进 / 修订', Format('%d · Family %d · Model %d · Stepping %d',
        [PInt(V, 'Revision'), PInt(V, 'Family'), (PInt(V, 'Revision') shr 8) and $F, PInt(V, 'Revision') and $F]));
      Volt := PInt(V, 'CurrentVoltage');
      if Volt > 0 then
        AddKV(G, '当前电压', Format('%.2f V', [Volt / 10]));

      Tmp := '';
      if PBoolVal(V, 'VirtualizationFirmwareEnabled') then
        Tmp := '固件虚拟化 已启用';
      if PBoolVal(V, 'SecondLevelAddressTranslationExtensions') then
      begin
        if Tmp <> '' then Tmp := Tmp + ' | ';
        Tmp := Tmp + 'SLAT 支持';
      end;
      if PBoolVal(V, 'VMMonitorModeExtensions') then
      begin
        if Tmp <> '' then Tmp := Tmp + ' | ';
        Tmp := Tmp + 'VT-x/AMD-V 支持';
      end;
      if Tmp <> '' then
        AddKV(G, '虚拟化 / 安全特性', Tmp);
      AddKV(G, '状态', CpuStatusName(PInt(V, 'CpuStatus')));
      AddKV(G, '设备 ID', PStr(V, 'DeviceID'));
      AddKV(G, '版本', PStr(V, 'Version'));
      AddKV(G, '角色', PStr(V, 'Role'));
    end;

  if N > 0 then
  begin
    AddKV(GSum, '型号', Result.CpuName);
    AddKV(GSum, '物理处理器（插槽）数', IntToStr(Sockets));
    AddKV(GSum, '物理核心总数', IntToStr(Cores));
    AddKV(GSum, '逻辑处理器总数', IntToStr(Threads));
    AddKV(GSum, '最高主频', FormatMHz(MaxMHz));
    AddKV(GSum, '指令集架构', ArchFirst);
    if SumL2 > 0 then
      AddKV(GSum, '二级缓存合计', Format('%s KB', [FormatFloat('#,##0', SumL2)]));
    if SumL3 > 0 then
      AddKV(GSum, '三级缓存合计', Format('%s KB', [FormatFloat('#,##0', SumL3)]));
    AddKV(GSum, '说明', '多路系统按物理处理器分别列出；核心/线程为各处理器之和。');
  end
  else
    GSum.AddRow('状态', '未获取到 WMI 处理器信息；实时使用率仍由 GetSystemTimes 提供');

  Result.CpuSockets := Sockets;
  Result.CpuCores := Cores;
  Result.CpuThreads := Threads;
  if MaxMHz > 0 then Result.CpuMaxMHz := MaxMHz;
end;

{ ============================ 内存 ==================================== }

procedure BuildMemory(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G, GSum, GUse: THwGroup;
  N, ArrIdx: Integer;
  ModuleBytes, SumModules, Speed, CfgSpeed, SMType, MType, FF, Volt: Int64;
  Tmp, Slot, Manu, Part, Serial, Val: string;
begin
  S := Result.AddSection('memory', '内存', '物理内存容量、每条内存条的 SPD 信息与内存阵列规格');
  GSum := S.AddGroup('内存汇总');
  GUse := S.AddGroup('系统内存使用（采集时）');
  N := 0;
  SumModules := 0;

  { 先写系统内存使用 }
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_OperatingSystem');
  if FirstObject(Res, V) then
  begin
    AddKV(GUse, '可见物理内存', FormatBytes(PInt(V, 'TotalVisibleMemorySize') * 1024));
    AddKV(GUse, '可用物理内存', FormatBytes(PInt(V, 'FreePhysicalMemory') * 1024));
    AddKV(GUse, '虚拟内存总量', FormatBytes(PInt(V, 'TotalVirtualMemorySize') * 1024));
    AddKV(GUse, '可用虚拟内存', FormatBytes(PInt(V, 'FreeVirtualMemory') * 1024));
    if PInt(V, 'SizeStoredInPagingFiles') > 0 then
      AddKV(GUse, '页面文件大小', FormatBytes(PInt(V, 'SizeStoredInPagingFiles') * 1024));
  end
  else
    GUse.AddRow('状态', 'WMI 未返回系统内存使用数据');

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_PhysicalMemory');
  Enum := GetResEnum(Res);
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      ModuleBytes := PInt(V, 'Capacity');
      Inc(SumModules, ModuleBytes);
      Slot := PStr(V, 'DeviceLocator');
      Manu := PStr(V, 'Manufacturer');
      Part := PStr(V, 'PartNumber');
      Serial := PStr(V, 'SerialNumber');
      G := S.AddGroup(Format('内存条 %d · %s', [N, Slot]));
      AddKV(G, '容量', FormatBytes(ModuleBytes));
      AddKV(G, '插槽', Slot);
      AddKV(G, '通道 / 节点', PStr(V, 'BankLabel'));
      AddKV(G, '厂商', Manu);
      AddKV(G, '部件号', Part);
      AddKV(G, '序列号', Serial);
      SMType := PInt(V, 'SMBIOSMemoryType');
      MType := PInt(V, 'MemoryType');
      if SMType > 0 then
        AddKV(G, '内存类型', MemTypeName(SMType))
      else if MType > 0 then
        AddKV(G, '内存类型', MemTypeName(MType))
      else
        AddKV(G, '内存类型', '未报告');
      FF := PInt(V, 'FormFactor');
      if FF > 0 then
        AddKV(G, '外形规格', FormFactorName(FF));
      Speed := PInt(V, 'Speed');
      CfgSpeed := PInt(V, 'ConfiguredClockSpeed');
      if Speed > 0 then
        Tmp := Format('%d MHz', [Speed])
      else
        Tmp := '未报告';
      if (CfgSpeed > 0) and (CfgSpeed <> Speed) then
        Tmp := Tmp + Format('（实际运行 %d MHz）', [CfgSpeed]);
      AddKV(G, '频率', Tmp);
      if PInt(V, 'TotalWidth') > 0 then
        AddKV(G, '数据宽度 / 总宽度',
          Format('%d 位 / %d 位（%s）', [PInt(V, 'DataWidth'), PInt(V, 'TotalWidth'),
            IfStr(PInt(V, 'TotalWidth') > PInt(V, 'DataWidth'), '含 ECC 校验位', '非 ECC')]));
      Volt := PInt(V, 'ConfiguredVoltage');
      if Volt > 0 then
        AddKV(G, '配置电压', Format('%.3f V', [Volt / 1000]));
      AddKV(G, '设备标签', PStr(V, 'Tag'));
    end;

  if N = 0 then
  begin
    G := S.AddGroup('内存条');
    G.AddRow('状态', '未获取到 Win32_PhysicalMemory 数据（虚拟机或固件未提供 SPD 信息）');
  end;

  { 内存阵列 }
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_PhysicalMemoryArray');
  Enum := GetResEnum(Res);
  ArrIdx := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(ArrIdx);
      G := S.AddGroup(Format('内存阵列 %d', [ArrIdx]));
      if PInt(V, 'MaxCapacityEx') > 0 then
        AddKV(G, '最大支持容量', FormatBytes(PInt(V, 'MaxCapacityEx') * 1024))
      else if PInt(V, 'MaxCapacity') > 0 then
        AddKV(G, '最大支持容量', FormatBytes(PInt(V, 'MaxCapacity') * 1024));
      AddKV(G, '内存插槽总数', IntToStr(PInt(V, 'MemoryDevices')));
      AddKV(G, '用途', MemArrayUseName(PInt(V, 'Use')));
      AddKV(G, '错误纠正', MemoryErrorCorrectionName(PInt(V, 'MemoryErrorCorrection')));
      AddKV(G, '标签', PStr(V, 'Tag'));
    end;

  { 汇总组最后补全，因为需要先遍历全部内存条 }
  AddKV(GSum, '物理内存总量', FormatBytes(SumModules));
  AddKV(GSum, '已安装内存条', Format('%d 条', [N]));
  if N > 0 then
    AddKV(GSum, '单条平均容量', FormatBytes(SumModules div N));
  AddKV(GSum, '操作系统可见内存', FormatBytes(Result.MemTotalMB * 1024 * 1024));
  Val := Format('WMI 读取 %d 条内存条', [N]);
  if Result.ErrorText <> '' then
    AddKV(GSum, '采集备注', Val);

  Result.MemModules := N;
  if Result.MemTotalMB = 0 then
    Result.MemTotalMB := SumModules div (1024 * 1024);
end;

{ ============================ 显卡与显示 ============================== }

procedure BuildGpu(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G, GSum: THwGroup;
  N, M: Integer;
  Name, Mode, Tmp: string;
  ARam, Cnt: Int64;
  PrimarySet: Boolean;
begin
  S := Result.AddSection('gpu', '显卡与显示', '显示适配器、显存、驱动与显示器（EDID）信息');
  GSum := S.AddGroup('显示汇总');
  N := 0;
  PrimarySet := False;

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_VideoController');
  Enum := GetResEnum(Res);
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      Name := PStr(V, 'Name');
      G := S.AddGroup(Format('显示适配器 %d · %s', [N, Name]));
      AddKV(G, '名称', Name);
      AddKV(G, '图形处理器', PStr(V, 'VideoProcessor'));
      AddKV(G, '厂商', PStr(V, 'AdapterCompatibility'));
      ARam := PUnsigned32(V, 'AdapterRAM');
      if ARam > 0 then
      begin
        Tmp := FormatBytes(ARam);
        if ARam >= 4160749568 then
          Tmp := Tmp + '（WMI 32 位字段上限，实际显存可能更大）';
        AddKV(G, '显存容量', Tmp);
      end
      else
        AddKV(G, '显存容量', '未报告（集成显卡共享系统内存或驱动未提供）');
      Mode := PStr(V, 'VideoModeDescription');
      AddKV(G, '当前显示模式', Mode);
      if PInt(V, 'CurrentHorizontalResolution') > 0 then
        AddKV(G, '分辨率 / 刷新率',
          Format('%d x %d @ %d Hz · %d 位色', [PInt(V, 'CurrentHorizontalResolution'),
            PInt(V, 'CurrentVerticalResolution'), PInt(V, 'CurrentRefreshRate'), PInt(V, 'CurrentBitsPerPixel')]));
      AddKV(G, '显存类型', VideoMemTypeName(PInt(V, 'VideoMemoryType')));
      AddKV(G, '视频架构', VideoArchName(PInt(V, 'VideoArchitecture')));
      AddKV(G, '驱动版本', PStr(V, 'DriverVersion'));
      AddKV(G, '驱动日期', PDateText(V, 'DriverDate'));
      AddKV(G, '驱动信息文件', PStr(V, 'InfFilename'));
      AddKV(G, '设备 ID', PStr(V, 'PNPDeviceID'));
      Tmp := PStr(V, 'InstalledDisplayDrivers');
      if Tmp <> '' then
      begin
        if Pos(',', Tmp) > 0 then Tmp := Copy(Tmp, 1, Pos(',', Tmp) - 1);
        AddKV(G, '显示驱动文件', Tmp);
      end;

      if (not PrimarySet) and (not IsBasicDisplayName(Name)) then
      begin
        PrimarySet := True;
        Result.GpuName := Name;
        Result.GpuVramMB := ARam div (1024 * 1024);
      end;
      if Result.GpuName = '' then
      begin
        Result.GpuName := Name;
        Result.GpuVramMB := ARam div (1024 * 1024);
      end;
    end;

  if N > 0 then
  begin
    AddKV(GSum, '主显示适配器', Result.GpuName);
    if Result.GpuVramMB > 0 then
      AddKV(GSum, '主适配器显存', FormatBytes(Result.GpuVramMB * 1024 * 1024));
    AddKV(GSum, '显示适配器数量', IntToStr(N));
    if Result.GpuVramMB >= 4095 then
      AddKV(GSum, '备注', 'WMI 的 AdapterRAM 为 32 位字段，4 GB 及以上显存会被截断显示。');
  end
  else
    GSum.AddRow('状态', 'WMI 未返回 Win32_VideoController 数据');

  { 显示器 EDID（root\WMI） }
  Res := Wmi.Query('root\WMI', 'SELECT * FROM WmiMonitorID');
  Enum := GetResEnum(Res);
  M := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(M);
      Tmp := PU16Text(V, 'UserFriendlyName');
      if Tmp = '' then
        Tmp := PU16Text(V, 'ProductCodeID');
      G := S.AddGroup('显示器 ' + IntToStr(M) + ' · ' + Tmp);
      AddKV(G, '名称', Tmp);
      AddKV(G, '厂商', MonitorVendorName(PU16Text(V, 'ManufacturerName')));
      AddKV(G, '产品代码', PU16Text(V, 'ProductCodeID'));
      AddKV(G, '序列号', PU16Text(V, 'SerialNumberID'));
      Cnt := PInt(V, 'YearOfManufacture');
      if Cnt > 1990 then
        AddKV(G, '生产年份 / 周', Format('%d 年 第 %d 周', [Cnt, PInt(V, 'WeekOfManufacture')]));
      AddKV(G, '实例名称', PStr(V, 'InstanceName'));
      if PStr(V, 'Active') <> '' then
        AddKV(G, '活动状态', PStr(V, 'Active'));
    end;
  if M = 0 then
  begin
    G := S.AddGroup('显示器');
    G.AddRow('状态', 'WMI 未返回显示器 EDID 信息（远程桌面、虚拟机或显示器不支持 DDC/CI）');
  end
  else
  begin
    Res := Wmi.Query('root\WMI', 'SELECT * FROM WmiMonitorBasicDisplayParams');
    Enum := GetResEnum(Res);
    M := 0;
    if Enum <> nil then
      while Enum.Next(1, V, Fetched) = S_OK do
      begin
        Inc(M);
        G := S.AddGroup('显示器基本参数 ' + IntToStr(M));
        Tmp := PStr(V, 'InstanceName');
        AddKV(G, '实例名称', Tmp);
        Cnt := PInt(V, 'MaxHorizontalImageSize');
        if Cnt > 0 then
          AddKV(G, '可视尺寸', Format('%d x %d cm（约 %.1f 英寸对角线）',
            [Cnt, PInt(V, 'MaxVerticalImageSize'),
             Sqrt(Sqr(Cnt) + Sqr(PInt(V, 'MaxVerticalImageSize'))) / 2.54]));
        if PInt(V, 'VideoInputType') = 1 then
          AddKV(G, '输入接口', '数字 (TMDS / DisplayPort / HDMI)')
        else
          AddKV(G, '输入接口', '模拟 (VGA)');
      end;
  end;
end;

{ ============================ 存储 ==================================== }

procedure BuildStorage(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G, GSum, GVol: THwGroup;
  Map: TStringList;
  N, Idx, Miss, VolCnt: Integer;
  Size, Speed: Int64;
  Tmp, Model, Key: string;
  SSD, HDD, VolTotal, VolUsed, FreeB: Int64;
  VolUsage: Integer;
begin
  S := Result.AddSection('storage', '存储设备', '物理磁盘、固态硬盘健康、分区与逻辑卷');
  GSum := S.AddGroup('存储汇总');
  Map := TStringList.Create;
  try
    Map.CaseSensitive := False;
    N := 0;
    SSD := 0;
    HDD := 0;
    Size := 0;

    { 首选 Storage 命名空间：包含介质类型、总线类型与健康状态 }
    Res := Wmi.Query('root\Microsoft\Windows\Storage', 'SELECT * FROM MSFT_PhysicalDisk');
    Enum := GetResEnum(Res);
    if Enum <> nil then
      while Enum.Next(1, V, Fetched) = S_OK do
      begin
        Inc(N);
        Key := PStr(V, 'DeviceId');
        Model := PStr(V, 'FriendlyName');
        if Model = '' then Model := PStr(V, 'Model');
        G := S.AddGroup(Format('磁盘 %s · %s', [Key, Model]));
        Map.AddObject(Key, G);
        Size := PInt(V, 'Size');
        Inc(Result.DiskTotalBytes, Size);
        Tmp := PStr(V, 'MediaType');
        if Tmp = '4' then Inc(SSD) else if Tmp = '3' then Inc(HDD);
        AddKV(G, '型号', Model);
        AddKV(G, '介质类型', MediaTypeName(StrToIntDef(Tmp, 0)));
        AddKV(G, '总线类型', BusTypeName(PInt(V, 'BusType')));
        AddKV(G, '容量', FormatBytes(Size));
        AddKV(G, '序列号', PStr(V, 'SerialNumber'));
        AddKV(G, '固件版本', PStr(V, 'FirmwareVersion'));
        AddKV(G, '健康状态', HealthName(PInt(V, 'HealthStatus')));
        Speed := PInt(V, 'SpindleSpeed');
        if Speed > 0 then
          AddKV(G, '主轴转速', Format('%d RPM', [Speed]))
        else if Speed = 0 then
          AddKV(G, '主轴转速', '0 RPM（固态硬盘 / 无机械主轴）');
        AddKV(G, '逻辑 / 物理扇区',
          Format('%d B / %d B', [PInt(V, 'LogicalSectorSize'), PInt(V, 'PhysicalSectorSize')]));
        AddKV(G, '物理位置', PStr(V, 'PhysicalLocation'));
        AddKV(G, '设备 ID', Key);
      end;

    { 补充 Win32_DiskDrive 的信息，并按 Index 合并到已有分组（精简属性列表，约 60 ms） }
    Res := Wmi.Query('root\CIMV2',
      'SELECT Index,Model,Caption,InterfaceType,SerialNumber,FirmwareRevision,Size,' +
      'BytesPerSector,Partitions,MediaType,PNPDeviceID FROM Win32_DiskDrive');
    Enum := GetResEnum(Res);
    Miss := 0;
    if Enum <> nil then
      while Enum.Next(1, V, Fetched) = S_OK do
      begin
        Size := PInt(V, 'Size');
        if Size <= 0 then Continue; { 空读卡器 / 未插入介质 }
        Idx := PInt(V, 'Index');
        Key := IntToStr(Idx);
        G := nil;
        if Map.IndexOf(Key) >= 0 then
          G := THwGroup(Map.Objects[Map.IndexOf(Key)]);
        if G = nil then
        begin
          Inc(Miss);
          Model := PStr(V, 'Model');
          if Model = '' then Model := PStr(V, 'Caption');
          G := S.AddGroup(Format('磁盘 %s · %s', [Key, Model]));
          Map.AddObject(Key, G);
          AddKV(G, '型号', Model);
          AddKV(G, '容量', FormatBytes(Size));
        end;
        AddKV(G, '接口类型', PStr(V, 'InterfaceType'));
        AddKV(G, 'WMI 型号', PStr(V, 'Model'));
        AddKV(G, 'WMI 序列号', PStr(V, 'SerialNumber'));
        AddKV(G, '磁盘固件', PStr(V, 'FirmwareRevision'));
        AddKV(G, '扇区大小', Format('%d 字节', [PInt(V, 'BytesPerSector')]));
        AddKV(G, '分区数量', IntToStr(PInt(V, 'Partitions')));
        AddKV(G, '介质描述', PStr(V, 'MediaType'));
        AddKV(G, 'WMI 索引', Key);
        if Map.IndexOf(Key) < 0 then
          Inc(Result.DiskTotalBytes, Size);
      end;

    Result.DiskCount := N + Miss;
    Result.DiskSsdCount := SSD;
    Result.DiskHddCount := HDD;
    if N = 0 then
      Result.DiskCount := Miss;

    { 分区列表 }
    GVol := S.AddGroup('分区列表');
    Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_DiskPartition');
    Enum := GetResEnum(Res);
    VolCnt := 0;
    if Enum <> nil then
      while Enum.Next(1, V, Fetched) = S_OK do
      begin
        Inc(VolCnt);
        Tmp := PStr(V, 'Name');
        if Tmp = '' then
          Tmp := Format('磁盘 %d · 分区 %d', [PInt(V, 'DiskIndex'), PInt(V, 'Index')]);
        AddKV(GVol, Tmp, Format('%s · %s · 起始偏移 %s', [PStr(V, 'Type'), FormatBytes(PInt(V, 'Size')),
          FormatBytes(PInt(V, 'StartingOffset'))]));
      end;
    if VolCnt = 0 then
      GVol.AddRow('状态', 'WMI 未返回 Win32_DiskPartition 数据');

    { 逻辑卷 }
    GVol := S.AddGroup('逻辑卷');
    Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_LogicalDisk');
    Enum := GetResEnum(Res);
    VolTotal := 0;
    VolUsed := 0;
    VolCnt := 0;
    if Enum <> nil then
      while Enum.Next(1, V, Fetched) = S_OK do
      begin
        Size := PInt(V, 'Size');
        FreeB := PInt(V, 'FreeSpace');
        if PInt(V, 'DriveType') <> 3 then Continue; { 固定磁盘卷 }
        if Size <= 0 then Continue;
        Inc(VolCnt);
        Inc(VolTotal, Size);
        Inc(VolUsed, Size - FreeB);
        if Size > 0 then
          VolUsage := Round((Size - FreeB) * 100 / Size)
        else
          VolUsage := 0;
        Tmp := PStr(V, 'DeviceID');
        if PStr(V, 'VolumeName') <> '' then
          Tmp := Tmp + ' ' + PStr(V, 'VolumeName');
        AddKV(GVol, Tmp, Format('%s · %s · 已用 %s / 总计 %s（%d%%）· 可用 %s · 序列号 %s',
          [PStr(V, 'FileSystem'), IfStr(PInt(V, 'DriveType') = 3, '本地固定卷', '其他'),
           FormatBytes(Size - FreeB), FormatBytes(Size), VolUsage, FormatBytes(FreeB),
           PStr(V, 'VolumeSerialNumber')]));
      end;
    if VolCnt = 0 then
      GVol.AddRow('状态', 'WMI 未返回 Win32_LogicalDisk 数据');

    Result.VolumeCount := VolCnt;
    Result.VolumeTotalBytes := VolTotal;
    Result.VolumeUsedBytes := VolUsed;

    { 汇总 }
    AddKV(GSum, '物理磁盘数量', IntToStr(Result.DiskCount));
    AddKV(GSum, '物理磁盘总容量', FormatBytes(Result.DiskTotalBytes));
    if (SSD > 0) or (HDD > 0) then
      AddKV(GSum, '介质构成', Format('%d 块 SSD · %d 块 HDD', [SSD, HDD]));
    AddKV(GSum, '本地固定卷数量', IntToStr(VolCnt));
    AddKV(GSum, '卷总容量', FormatBytes(VolTotal));
    AddKV(GSum, '卷已用空间', FormatBytes(VolUsed));
    if VolTotal > 0 then
      AddKV(GSum, '卷平均使用率', Format('%d%%', [Round(VolUsed * 100 / VolTotal)]));

    { 可靠性计数器（温度 / 通电时间等） }
    G := S.AddGroup('磁盘可靠性（SMART / 温度）');
    Res := Wmi.Query('root\Microsoft\Windows\Storage', 'SELECT * FROM MSFT_StorageReliabilityCounter');
    Enum := GetResEnum(Res);
    if Enum <> nil then
      while Enum.Next(1, V, Fetched) = S_OK do
      begin
        Tmp := PStr(V, 'DeviceId');
        if PStr(V, 'Temperature') <> '' then
          AddKV(G, '磁盘 ' + Tmp + ' 温度', PStr(V, 'Temperature') + ' °C');
        if PStr(V, 'PowerOnHours') <> '' then
          AddKV(G, '磁盘 ' + Tmp + ' 通电时间', PStr(V, 'PowerOnHours') + ' 小时');
        if PStr(V, 'Wear') <> '' then
          AddKV(G, '磁盘 ' + Tmp + ' 磨损度', PStr(V, 'Wear') + '%');
      end;
    if G.RowCount = 0 then
      G.AddRow('状态', '不可用（MSFT_StorageReliabilityCounter 未返回数据：通常需要管理员权限，或磁盘/驱动不支持 NVMe/ATA 可靠性计数）');
  finally
    Map.Free;
  end;
end;

{ ============================ 网络 ==================================== }

procedure BuildNetwork(Result: THwSnapshot; Wmi: TWmi);
var
  Res, Res2, V, V2, Cfg: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G, GVirt: THwGroup;
  N, SpeedMbps, CfgCount, k: Integer;
  IsPhys, Enabled: Boolean;
  Prod, Tmp, ConnId: string;
  Speed: Int64;
  BestScore, Score: Integer;
  HasGw: Boolean;
  CfgIndex: array of Integer;
  CfgObj: array of OleVariant;
begin
  S := Result.AddSection('network', '网络适配器', '物理网卡、链路速率、MAC 地址、IP 配置与实时流量');
  N := 0;
  BestScore := -1;
  GVirt := nil;
  CfgCount := 0;

  { 一次性读取全部网络配置，按 Index 在内存中匹配，避免每块网卡重复发起 WMI 查询 }
  Res2 := Wmi.Query('root\CIMV2',
    'SELECT Index,Description,IPAddress,IPSubnet,DefaultIPGateway,DNSServerSearchOrder,' +
    'DHCPEnabled,DHCPServer FROM Win32_NetworkAdapterConfiguration');
  Enum := GetResEnum(Res2);
  if Enum <> nil then
    while Enum.Next(1, V2, Fetched) = S_OK do
    begin
      Inc(CfgCount);
      SetLength(CfgIndex, CfgCount);
      SetLength(CfgObj, CfgCount);
      CfgIndex[CfgCount - 1] := Integer(PInt(V2, 'Index'));
      CfgObj[CfgCount - 1] := V2;
    end;

  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_NetworkAdapter');
  Enum := GetResEnum(Res);
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Prod := PStr(V, 'ProductName');
      if Prod = '' then Prod := PStr(V, 'Name');
      if Prod = '' then Continue;
      ConnId := PStr(V, 'NetConnectionID');
      IsPhys := PBool(V, 'PhysicalAdapter', IsPhys) and IsPhys;
      if IsPhys and IsVirtualNetName(Prod) then IsPhys := False;
      Enabled := PBool(V, 'NetEnabled', Enabled) and Enabled;

      if not IsPhys then
      begin
        { 虚拟 / 非物理适配器只做汇总，不计入物理网卡 }
        if AnsiContainsText(Prod, 'Kernel Debug') then Continue;
        if GVirt = nil then
          GVirt := S.AddGroup('其他网络适配器（虚拟 / 已禁用）');
        AddKV(GVirt, Prod, Trim(Format('%s · 状态：%s', [ConnId, NetConnName(PInt(V, 'NetConnectionStatus'))])));
        Continue;
      end;

      Inc(N);
      G := S.AddGroup(Format('网卡 %d · %s', [N, Prod]));
      AddKV(G, '描述', Prod);
      AddKV(G, '连接名称', ConnId);
      AddKV(G, '厂商', PStr(V, 'Manufacturer'));
      AddKV(G, 'MAC 地址', PStr(V, 'MACAddress'));
      AddKV(G, '连接状态', NetConnName(PInt(V, 'NetConnectionStatus')));
      if Enabled then AddKV(G, '已启用', '是') else AddKV(G, '已启用', '否');
      Speed := PInt(V, 'Speed');
      if (Speed > 0) and (Speed < 100000000000) then
      begin
        SpeedMbps := Speed div 1000000;
        AddKV(G, '链路速率', FormatLinkSpeed(SpeedMbps));
      end
      else
        SpeedMbps := 0;
      AddKV(G, '适配器类型', PStr(V, 'AdapterType'));
      AddKV(G, '接口索引', Format('%d / 设备索引 %d', [PInt(V, 'InterfaceIndex'), PInt(V, 'Index')]));
      AddKV(G, 'GUID', PStr(V, 'GUID'));
      AddKV(G, '服务名', PStr(V, 'ServiceName'));
      AddKV(G, '即插即用 ID', PStr(V, 'PNPDeviceID'));

      { 在预读的配置数组中按 Index 匹配 }
      Cfg := Unassigned;
      for k := 0 to CfgCount - 1 do
        if CfgIndex[k] = Integer(PInt(V, 'Index')) then
        begin
          Cfg := CfgObj[k];
          Break;
        end;
      HasGw := False;
      if not VarIsEmpty(Cfg) then
      begin
        Tmp := JoinVariantArray(PVal(Cfg, 'IPAddress'), ', ');
        if Tmp <> '' then AddKV(G, 'IP 地址', Tmp);
        Tmp := JoinVariantArray(PVal(Cfg, 'IPSubnet'), ', ');
        if Tmp <> '' then AddKV(G, '子网掩码', Tmp);
        Tmp := JoinVariantArray(PVal(Cfg, 'DefaultIPGateway'), ', ');
        HasGw := Tmp <> '';
        if Tmp <> '' then AddKV(G, '默认网关', Tmp);
        Tmp := JoinVariantArray(PVal(Cfg, 'DNSServerSearchOrder'), ', ');
        if Tmp <> '' then AddKV(G, 'DNS 服务器', Tmp);
        AddKV(G, 'DHCP 已启用', PStr(Cfg, 'DHCPEnabled'));
        AddKV(G, 'DHCP 服务器', PStr(Cfg, 'DHCPServer'));
        AddKV(G, '配置说明', PStr(Cfg, 'Description'));
      end;

      { 记录物理网卡描述，供实时流量采样过滤 }
      Result.PhysicalNics.Add(Prod);

      { 选择主网卡：已连接优先，其次有网关，其次有速率 }
      Score := 0;
      if PInt(V, 'NetConnectionStatus') = 2 then Inc(Score, 100);
      if HasGw then Inc(Score, 50);
      if SpeedMbps > 0 then Inc(Score, 10);
      if ConnId <> '' then Inc(Score, 1);
      if Score > BestScore then
      begin
        BestScore := Score;
        Result.PrimaryNic := Prod;
        if ConnId <> '' then
          Result.PrimaryNicDesc := ConnId + ' · ' + Prod
        else
          Result.PrimaryNicDesc := Prod;
        Result.PrimaryNicMbps := SpeedMbps;
      end;
    end;

  Result.NetPhysicalCount := N;
  if N = 0 then
  begin
    G := S.AddGroup('网卡');
    G.AddRow('状态', '未发现物理网络适配器');
    Result.PhysicalNics.Clear;
  end;
end;

{ ============================ 电池与电源 ============================== }

procedure BuildBattery(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G: THwGroup;
  N: Integer;
  Pct: Int64;
begin
  S := Result.AddSection('battery', '电池与电源', '电池状态、容量与供电信息');
  N := 0;
  Result.HasBattery := False;
  Result.BatteryPct := -1;
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_Battery');
  Enum := GetResEnum(Res);
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      Result.HasBattery := True;
      G := S.AddGroup(Format('电池 %d · %s', [N, PStr(V, 'Name')]));
      AddKV(G, '名称', PStr(V, 'Name'));
      AddKV(G, '设备 ID', PStr(V, 'DeviceID'));
      AddKV(G, '状态', BatteryStatusName(PInt(V, 'BatteryStatus')));
      Pct := PInt(V, 'EstimatedChargeRemaining');
      if (Pct >= 0) and (Pct <= 100) then
      begin
        AddKV(G, '剩余电量', Format('%d%%', [Pct]));
        if Result.BatteryPct < 0 then Result.BatteryPct := Pct;
      end;
      if PInt(V, 'EstimatedRunTime') < 71582788 then
        AddKV(G, '预计剩余时间', Format('%d 分钟', [PInt(V, 'EstimatedRunTime')]));
      if PInt(V, 'DesignCapacity') > 0 then
        AddKV(G, '设计容量', Format('%d mWh', [PInt(V, 'DesignCapacity')]));
      if PInt(V, 'FullChargeCapacity') > 0 then
        AddKV(G, '满充容量', Format('%d mWh', [PInt(V, 'FullChargeCapacity')]));
      if PInt(V, 'DesignVoltage') > 0 then
        AddKV(G, '标称电压', Format('%.1f V', [PInt(V, 'DesignVoltage') / 1000]));
      AddKV(G, '是否可充电', PStr(V, 'Rechargeable'));
      AddKV(G, '化学类型', PStr(V, 'Chemistry'));
    end;
  if N = 0 then
  begin
    G := S.AddGroup('电池');
    G.AddRow('状态', '未检测到电池（台式机、虚拟机或已移除电池）');
  end;

  G := S.AddGroup('电源与散热状态');
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_ComputerSystem');
  if FirstObject(Res, V) then
  begin
    AddKV(G, '自动管理页面文件', PStr(V, 'AutomaticManagedPagefile'));
    AddKV(G, '电源状态 PowerState', PStr(V, 'PowerState'));
    AddKV(G, '启动状态', PStr(V, 'BootupState'));
    AddKV(G, '系统散热状态', PStr(V, 'ThermalState'));
  end;
  G.AddRow('电源计划', '不可用（Win32_PowerPlan 未返回数据或需要管理员权限）');
end;

{ ============================ 音频与外设 ============================== }

procedure BuildPeripheral(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G: THwGroup;
  N: Integer;
  Tmp: string;
begin
  S := Result.AddSection('peripheral', '音频与外设', '声卡、键盘、鼠标与打印机等外设');

  G := S.AddGroup('音频设备');
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_SoundDevice');
  Enum := GetResEnum(Res);
  N := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      Tmp := PStr(V, 'ProductName');
      if Tmp = '' then Tmp := PStr(V, 'Name');
      AddKV(G, Format('音频设备 %d', [N]), Trim(Format('%s · %s · %s',
        [Tmp, PStr(V, 'Manufacturer'), PStr(V, 'Status')])));
    end;
  if N = 0 then
    G.AddRow('状态', 'WMI 未返回 Win32_SoundDevice 数据');

  G := S.AddGroup('键盘');
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_Keyboard');
  Enum := GetResEnum(Res);
  N := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      AddKV(G, Format('键盘 %d', [N]), Trim(Format('%s · 布局 %s · 功能键 %d · %s',
        [PStr(V, 'Description'), PStr(V, 'Layout'), PInt(V, 'NumberOfFunctionKeys'), PStr(V, 'Status')])));
    end;
  if N = 0 then
    G.AddRow('状态', 'WMI 未返回 Win32_Keyboard 数据');

  G := S.AddGroup('鼠标与指点设备');
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_PointingDevice');
  Enum := GetResEnum(Res);
  N := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      AddKV(G, Format('指点设备 %d', [N]), Trim(Format('%s · %s · 按键数 %d · %s',
        [PStr(V, 'HardwareType'), PStr(V, 'Manufacturer'), PInt(V, 'NumberOfButtons'), PStr(V, 'Status')])));
    end;
  if N = 0 then
    G.AddRow('状态', 'WMI 未返回 Win32_PointingDevice 数据');

  G := S.AddGroup('打印机');
  Res := Wmi.Query('root\CIMV2', 'SELECT Name,DriverName,PortName,Default,Status FROM Win32_Printer');
  Enum := GetResEnum(Res);
  N := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      Tmp := PStr(V, 'Name');
      if PBoolVal(V, 'Default') then Tmp := Tmp + '（默认）';
      AddKV(G, Tmp, Trim(Format('%s · 端口 %s · %s', [PStr(V, 'DriverName'), PStr(V, 'PortName'), PStr(V, 'Status')])));
    end;
  if N = 0 then
    G.AddRow('状态', 'WMI 未返回 Win32_Printer 数据');
end;

{ ============================ 温度与传感器 ============================ }

procedure BuildSensors(Result: THwSnapshot; Wmi: TWmi);
var
  Res, V: OleVariant;
  Enum: IEnumVARIANT;
  Fetched: Cardinal;
  S: THwSection;
  G: THwGroup;
  N, Code: Integer;
  Tmp: string;
  K: Double;
begin
  S := Result.AddSection('sensors', '温度与传感器', '温度、风扇与磁盘健康数据（受固件与驱动开放程度限制）');
  Result.HasCpuTemp := False;
  Result.HasDiskTemp := False;
  Result.CpuTempC := -1;
  Result.DiskTempC := -1;

  G := S.AddGroup('数据可得性说明');
  G.AddRow('CPU 温度', '不可用：x86 处理器温度需读取 MSR/EC，通常由 PawnIO 等内核驱动提供；本程序不加载驱动。');
  G.AddRow('GPU 温度', '不可用：需厂商 SDK（NVAPI / ADL）或内核驱动；本程序不引入厂商运行库。');
  G.AddRow('磁盘温度 / 通电时间', '依赖 Storage 可靠性计数器，通常需要管理员权限；若 WMI 返回为空则标注不可用。');
  G.AddRow('风扇 / 主板电压', '依赖 EC / SuperIO 驱动或厂商 WMI 接口，多数桌面主板未公开。');
  G.AddRow('实时替代指标', 'CPU 使用率、内存占用、磁盘读写吞吐、网络吞吐、GPU 负载与显存占用可正常采集，见“实时监控”。');

  G := S.AddGroup('风扇');
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_Fan');
  Enum := GetResEnum(Res);
  N := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      Tmp := PStr(V, 'Name');
      if Tmp = '' then Tmp := Format('风扇 %d', [N]);
      AddKV(G, Tmp, Trim(Format('主动散热：%s · 状态：%s · 额定转速：%s',
        [PStr(V, 'ActiveCooling'), PStr(V, 'Status'), PStr(V, 'DesiredSpeed')])));
    end;
  if N = 0 then
    G.AddRow('状态', 'WMI 未返回风扇转速数据');

  G := S.AddGroup('温度探头');
  Res := Wmi.Query('root\CIMV2', 'SELECT * FROM Win32_TemperatureProbe');
  Enum := GetResEnum(Res);
  N := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      Tmp := PStr(V, 'Name');
      if Tmp = '' then Tmp := Format('温度探头 %d', [N]);
      Code := PInt(V, 'CurrentReading');
      if (Code > -2730) and (Code < 2000) then
        AddKV(G, Tmp, Format('%.1f °C', [Code / 10]))
      else
        AddKV(G, Tmp, '探头存在但未报告读数');
    end;
  if N = 0 then
    G.AddRow('状态', 'WMI 未返回温度探头数据');

  G := S.AddGroup('ACPI 热区');
  Res := Wmi.Query('root\WMI', 'SELECT * FROM MSAcpi_ThermalZoneTemperature');
  Enum := GetResEnum(Res);
  N := 0;
  if Enum <> nil then
    while Enum.Next(1, V, Fetched) = S_OK do
    begin
      Inc(N);
      K := PInt(V, 'CurrentTemperature') / 10 - 273.15;
      AddKV(G, PStr(V, 'InstanceName'), Format('%.1f °C', [K]));
    end;
  if N = 0 then
    G.AddRow('状态', 'ACPI 热区未公开温度（固件未提供 MSAcpi_ThermalZoneTemperature）');

  G := S.AddGroup('磁盘 SMART 预测');
  G.AddRow('状态', '未查询（MSStorageDriver_FailurePredictStatus 需厂商驱动或管理员权限，且本机查询耗时约 0.5 秒并返回空；按需开启）');
  G.AddRow('健康状态', '见“存储设备”分类中的 MSFT_PhysicalDisk HealthStatus 与可靠性计数器');
end;

{ ============================ 完整采集入口 ============================ }

function CollectSnapshot: THwSnapshot;
var
  Wmi: TWmi;
  StartTick, T0: DWORD;

  procedure Mark(const Name: string);
  begin
    CollectTimings := CollectTimings + Format('%s=%d; ', [Name, GetTickCount - T0]);
    T0 := GetTickCount;
  end;

begin
  StartTick := GetTickCount;
  T0 := StartTick;
  CollectTimings := '';
  Result := THwSnapshot.Create;
  Result.BuiltAt := Now;
  Wmi := nil;
  try
    try
      Wmi := TWmi.Create;
    except
      on E: Exception do
      begin
        Result.ErrorText := 'WMI 初始化失败: ' + E.Message;
        Exit;
      end;
    end;

    Mark('init');
    try BuildSystem(Result, Wmi); except on E: Exception do NoteError(Result, 'system', '系统概览', E); end;
    Mark('system');
    try BuildBoard(Result, Wmi); except on E: Exception do NoteError(Result, 'board', '主板与固件', E); end;
    Mark('board');
    try BuildCpu(Result, Wmi); except on E: Exception do NoteError(Result, 'cpu', '处理器', E); end;
    Mark('cpu');
    try BuildMemory(Result, Wmi); except on E: Exception do NoteError(Result, 'memory', '内存', E); end;
    Mark('memory');
    try BuildGpu(Result, Wmi); except on E: Exception do NoteError(Result, 'gpu', '显卡与显示', E); end;
    Mark('gpu');
    try BuildStorage(Result, Wmi); except on E: Exception do NoteError(Result, 'storage', '存储设备', E); end;
    Mark('storage');
    try BuildNetwork(Result, Wmi); except on E: Exception do NoteError(Result, 'network', '网络适配器', E); end;
    Mark('network');
    try BuildBattery(Result, Wmi); except on E: Exception do NoteError(Result, 'battery', '电池与电源', E); end;
    Mark('battery');
    try BuildPeripheral(Result, Wmi); except on E: Exception do NoteError(Result, 'peripheral', '音频与外设', E); end;
    Mark('peripheral');
    try BuildSensors(Result, Wmi); except on E: Exception do NoteError(Result, 'sensors', '温度与传感器', E); end;
    Mark('sensors');
  finally
    Wmi.Free;
  end;

  Result.TotalRows := Result.CountRows;
  Result.BuiltAt := Now;
  Result.CollectMs := Integer(GetTickCount - StartTick);
end;

{ ============ GPU 实时指标：PDH 通配符计数器（不经过 WMI/COM，单次 < 1 ms） ============ }
{ 旧实现对 Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine 做 WMI 查询，
  每次需枚举约 300 个实例、耗时约 1.6 s，是空闲 CPU 占用的主要来源；改为 PDH 通配符
  计数器后单次采样不到 1 ms，数值与任务管理器同源（GPU Engine / GPU Adapter Memory）。 }

var
  GGpuQuery: PDH_HQUERY;
  GGpuEngCounter: PDH_HCOUNTER;
  GGpuMemCounter: PDH_HCOUNTER;
  GGpuTried: Boolean;

procedure GpuPdhClose;
begin
  if GGpuQuery <> nil then
  begin
    PdhCloseQuery(GGpuQuery);
    GGpuQuery := nil;
  end;
  GGpuEngCounter := nil;
  GGpuMemCounter := nil;
end;

function GpuPdhOpen: Boolean;
begin
  if GGpuEngCounter <> nil then
  begin
    Result := True;
    Exit;
  end;
  Result := False;
  if GGpuTried then Exit; { 已失败过：不重复加载计数器 }
  GGpuTried := True;
  GpuPdhClose;
  if PdhOpenQueryA(nil, 0, GGpuQuery) <> 0 then
  begin
    GGpuQuery := nil;
    Exit;
  end;
  if PdhAddEnglishCounterA(GGpuQuery, '\GPU Engine(*)\Utilization Percentage', 0,
    GGpuEngCounter) <> 0 then
  begin
    GGpuEngCounter := nil;
    GpuPdhClose;
    Exit;
  end;
  { 显存计数器在部分系统/驱动上可能缺失；缺失时仅不显示显存占用 }
  if PdhAddEnglishCounterA(GGpuQuery, '\GPU Adapter Memory(*)\Dedicated Usage', 0,
    GGpuMemCounter) <> 0 then
    GGpuMemCounter := nil;
  PdhCollectQueryData(GGpuQuery); { 建立基线 }
  Result := True;
end;

function GpuPdhSum(Counter: PDH_HCOUNTER; var Count: DWORD; out Sum, Max: Double): Boolean;
var
  BufSize, ItemCount, I: DWORD;
  Buf: Pointer;
  Items: PPDH_FMT_COUNTERVALUE_ITEM_A;
begin
  Result := False;
  Count := 0;
  Sum := 0;
  Max := 0;
  if Counter = nil then Exit;
  BufSize := 0;
  ItemCount := 0;
  PdhGetFormattedCounterArrayA(Counter, PDH_FMT_DOUBLE or PDH_FMT_NOCAP100,
    BufSize, ItemCount, nil);
  if (BufSize = 0) or (ItemCount = 0) then Exit;
  GetMem(Buf, BufSize);
  try
    if PdhGetFormattedCounterArrayA(Counter, PDH_FMT_DOUBLE or PDH_FMT_NOCAP100,
      BufSize, ItemCount, Buf) = 0 then
    begin
      Items := PPDH_FMT_COUNTERVALUE_ITEM_A(Buf);
      for I := 0 to ItemCount - 1 do
      begin
        if Items^.FmtValue.CStatus = 0 then
        begin
          Sum := Sum + Items^.FmtValue.doubleValue;
          if Items^.FmtValue.doubleValue > Max then
            Max := Items^.FmtValue.doubleValue;
          Inc(Count);
        end;
        Inc(Items);
      end;
      Result := Count > 0;
    end;
  finally
    FreeMem(Buf);
  end;
end;

function CollectGpuSample: TGpuSample;
var
  Count: DWORD;
  Sum, Max: Double;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.MemUsedMB := -1;
  if not GpuPdhOpen then Exit;
  if PdhCollectQueryData(GGpuQuery) <> 0 then Exit;
  if not GpuPdhSum(GGpuEngCounter, Count, Sum, Max) then Exit; { 无 GPU 引擎实例 → 不可用 }
  Result.Valid := True;
  Result.Usage := ClampInt(Round(Sum), 0, 100);
  if (GGpuMemCounter <> nil) and GpuPdhSum(GGpuMemCounter, Count, Sum, Max) and (Max > 0) then
    Result.MemUsedMB := Trunc(Max) div (1024 * 1024)
  else
    Result.MemUsedMB := -1;
end;

initialization
  GGpuQuery := nil;
  GGpuEngCounter := nil;
  GGpuMemCounter := nil;
  GGpuTried := False;

finalization
  GpuPdhClose;

end.
