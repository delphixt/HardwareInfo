unit uMain;

{ 主窗体：W11 现代卡片界面 + CnPack 扁平按钮/面板 + StControls 内联编辑与时间编辑。
  所有 WMI 采集在后台线程执行，UI 线程只做轻量 API 采样与刷新。 }

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, ExtCtrls, StdCtrls, Clipbrd, Menus,
  W11Containers, W11Text, W11Range, W11Buttons, W11Edits, W11Layout, W11Flyouts,
  W11PropertyGrid, W11Navigation, W11Theme, W11Visuals, W11Color, W11Metrics,
  W11Lists, W11Charts, W11Status, W11StatusBar,
  CnButtons, CnPanel, StTimeEdit, StDateEdit, StWeekEdit, InlineEdit_vcl,
  uHwTypes, uHwCollect;

type
  TfrmMain = class(TForm)
    pnlTop: TCnPanel;
    lblTitle: TW11TextBlock;
    lblSubTitle: TW11TextBlock;
    lblTopStat: TW11TextBlock;
    sb: TW11StatusBar;
    nav: TW11NavigationView;

    pnlSide: TCnPanel;
    cardSide: TW11Card;
    lblSideTitle: TW11TextBlock;
    lblSideSub: TW11TextBlock;
    lblIntTitle: TW11TextBlock;
    cbInterval: TW11ComboBox;
    swAuto: TW11ToggleSwitch;
    btnRefresh: TCnButton;
    btnCopyPage: TW11Button;
    btnCopy: TW11Button;
    btnExport: TW11Button;
    lblAliasTitle: TW11TextBlock;
    edAlias: TInlineEdit;
    lblTimeTitle: TW11TextBlock;
    teDate: TStDateEdit;
    teWeek: TStWeekEdit;
    teTime: TStTimeEdit;
    lblStatTitle: TW11TextBlock;
    lblStat1: TW11TextBlock;
    lblStat2: TW11TextBlock;
    lblStat3: TW11TextBlock;
    lblSideNote: TW11TextBlock;

    pnlMain: TCnPanel;

    pnlOverview: TPanel;
    card1: TW11Card;
    lbl1: TW11TextBlock;
    val1: TW11TextBlock;
    sub1: TW11TextBlock;
    pb1: TW11ProgressBar;
    card2: TW11Card;
    lbl2: TW11TextBlock;
    val2: TW11TextBlock;
    sub2: TW11TextBlock;
    pb2: TW11ProgressBar;
    card3: TW11Card;
    lbl3: TW11TextBlock;
    val3: TW11TextBlock;
    sub3: TW11TextBlock;
    pb3: TW11ProgressBar;
    card4: TW11Card;
    lbl4: TW11TextBlock;
    val4: TW11TextBlock;
    sub4: TW11TextBlock;
    pb4: TW11ProgressBar;
    card5: TW11Card;
    lbl5: TW11TextBlock;
    val5: TW11TextBlock;
    sub5: TW11TextBlock;
    pb5: TW11ProgressBar;
    card6: TW11Card;
    lbl6: TW11TextBlock;
    val6: TW11TextBlock;
    sub6: TW11TextBlock;
    pb6: TW11ProgressBar;
    info: TW11InfoBar;
    cardSum: TW11Card;
    lblSumTitle: TW11TextBlock;
    lblSumOs: TW11TextBlock;
    lblSumBoard: TW11TextBlock;
    lblSumBios: TW11TextBlock;
    lblSumNet: TW11TextBlock;
    lblSparkTitle: TW11TextBlock;
    spark: TW11Sparkline;

    pnlLive: TPanel;
    cardChart: TW11Card;
    lblLiveTitle: TW11TextBlock;
    lblLiveSub: TW11TextBlock;
    chart: TW11Chart;
    cardL1: TW11Card;
    lblL1: TW11TextBlock;
    valL1: TW11TextBlock;
    subL1: TW11TextBlock;
    cardL2: TW11Card;
    lblL2: TW11TextBlock;
    valL2: TW11TextBlock;
    subL2: TW11TextBlock;
    cardL3: TW11Card;
    lblL3: TW11TextBlock;
    valL3: TW11TextBlock;
    subL3: TW11TextBlock;
    cardL4: TW11Card;
    lblL4: TW11TextBlock;
    valL4: TW11TextBlock;
    subL4: TW11TextBlock;
    infoLive: TW11InfoBar;
    lblLiveHint: TW11TextBlock;

    pnlDetail: TPanel;
    cardDetail: TW11Card;
    lblDetTitle: TW11TextBlock;
    lblDetSub: TW11TextBlock;
    grid: TW11PropertyGrid;

    pnlAbout: TPanel;
    cardAbout: TW11Card;
    lblAbtTitle: TW11TextBlock;
    lblAbtSub: TW11TextBlock;
    lblAbtIntro: TW11TextBlock;
    gridAbout: TW11PropertyGrid;

    timer: TTimer;

    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure TimerTimer(Sender: TObject);
    procedure navChange(Sender: TObject);
    procedure cbIntervalChange(Sender: TObject);
    procedure swAutoChange(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnCopyPageClick(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure edAliasCommit(Sender: TObject; const NewText: string);
    procedure teDateMenu(Sender: TObject; Menu: TPopupMenu; X, Y: Integer;
      var Handled: Boolean);
    procedure teWeekMenu(Sender: TObject; Menu: TPopupMenu; X, Y: Integer;
      var Handled: Boolean);
    procedure teTimeMenu(Sender: TObject; Menu: TPopupMenu; X, Y: Integer;
      var Handled: Boolean);
    procedure miCopyRowClick(Sender: TObject);
    procedure miCopyPageClick(Sender: TObject);
    procedure MenuTimerTimer(Sender: TObject);
  private
    FSnap: THwSnapshot;
    FLive: THwLive;
    FSampler: TLiveSampler;
    FWorker: THwWorker;
    FSeriesCpu: TW11ChartSeries;
    FSeriesMem: TW11ChartSeries;
    FHistCpu: array[0..29] of Integer;
    FHistMem: array[0..29] of Integer;
    FSecondsSinceFull: Integer;
    FGpuTick: Integer;
    FIntervalSec: Integer;
    FAutoRefresh: Boolean;
    FNavBuilt: Boolean;
    FBusyFull: Boolean;
    FUpdatingNav: Boolean;
    FChartReady: Boolean;
    FLayoutReady: Boolean;
    FAlias: string;
    FSBStatus: TW11StatusPanel;
    FSBCollect: TW11StatusPanel;
    FSBPerf: TW11StatusPanel;
    FSBGpu: TW11StatusPanel;
    FPageMenu: TPopupMenu;
    FmiCopyRow: TMenuItem;
    FmiCopyPage: TMenuItem;
    FMenuTimer: TTimer;
    FMenuPoint: TPoint;
    FMenuRowText: string;
    procedure WMHwFullReady(var Msg: TMessage); message WM_HW_FULL_READY;
    procedure WMHwGpuReady(var Msg: TMessage); message WM_HW_GPU_READY;
    procedure InitSide;
    procedure InitAbout;
    procedure InitPageMenu;
    procedure InitStatusBar;
    procedure InitChart;
    procedure RebuildNav;
    procedure ShowPage(Index: Integer);
    procedure FillGrid(Sec: THwSection);
    procedure OnSnapshotReady;
    procedure OnGpuReady;
    procedure RequestRefresh;
    procedure UpdateLiveUI;
    procedure UpdateStaticUI;
    procedure PushHistory;
    procedure UpdateChart;
    procedure SetInfo(const ATitle, AMsg: string; AKind: Integer);
    function CurrentSection: THwSection;
    function CurrentPageTag: Integer;
    function BuildReportText: string;
    function BuildPageText(ATag: Integer): string;
    function BuildRowTextAt(ATag: Integer; const SP: TPoint): string;
    function HitPageTag(const SP: TPoint): Integer;
    procedure CopyCurrentPage;
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    procedure DoExport;
    procedure SetStatus(const S: string);
    procedure LayoutAll;
  public
  end;

var
  frmMain: TfrmMain;

implementation

function ShortGpuName(const S: string): string;
begin
  Result := Trim(S);
  Result := StringReplace(Result, 'NVIDIA GeForce ', '', [rfReplaceAll]);
  Result := StringReplace(Result, 'NVIDIA ', '', [rfReplaceAll]);
  Result := StringReplace(Result, 'AMD Radeon(TM) ', 'Radeon ', [rfReplaceAll]);
  Result := StringReplace(Result, 'AMD Radeon ', 'Radeon ', [rfReplaceAll]);
  Result := StringReplace(Result, 'Intel(R) ', 'Intel ', [rfReplaceAll]);
end;

function ShortNetDesc(const S: string): string;
var
  P: Integer;
begin
  Result := Trim(S);
  P := Pos(' · ', Result);
  if P > 0 then
    Result := Copy(Result, P + 3, MaxInt);
  Result := StringReplace(Result, ' Network Connection', '', [rfReplaceAll]);
  Result := StringReplace(Result, '(R)', '', [rfReplaceAll]);
  Result := StringReplace(Result, '(r)', '', [rfReplaceAll]);
  Result := StringReplace(Result, '(TM)', '', [rfReplaceAll]);
  Result := StringReplace(Result, '(tm)', '', [rfReplaceAll]);
  Result := Trim(Result);
end;

procedure LayoutInfoCard(Card: TW11Card; Lbl, Val, SubTxt: TW11TextBlock;
  Bar: TW11ProgressBar; X, Y, W, H: Integer);
begin
  Card.SetBounds(X, Y, W, H);
  Lbl.SetBounds(16, 6, W - 32, 20);
  Val.SetBounds(16, 24, W - 32, 34);
  SubTxt.SetBounds(16, 62, W - 32, 16);
  if Bar <> nil then
    Bar.SetBounds(16, H - 18, W - 32, 8);
end;

procedure LayoutMiniCard(Card: TW11Card; Lbl, Val, SubTxt: TW11TextBlock;
  X, Y, W, H: Integer);
begin
  Card.SetBounds(X, Y, W, H);
  Lbl.SetBounds(14, 10, W - 28, 18);
  Val.SetBounds(14, 28, W - 28, 32);
  SubTxt.SetBounds(14, 64, W - 28, 16);
end;

procedure TrimWorkingSet;
begin
  { WMI 采集会产生大量临时 COM 对象，完成后主动收缩工作集以降低常驻内存 }
  try
    SetProcessWorkingSetSize(GetCurrentProcess, DWORD(-1), DWORD(-1));
  except
  end;
end;

{$R *.dfm}

{ ---------------------------- 小工具 ---------------------------- }

function HistToStr(const A: array of Integer): string;
var
  i: Integer;
begin
  Result := '';
  for i := Low(A) to High(A) do
  begin
    if i > Low(A) then Result := Result + ',';
    Result := Result + IntToStr(A[i]);
  end;
end;

function ShortCpuName(const S: string): string;
begin
  Result := S;
  Result := StringReplace(Result, '(R)', '', [rfReplaceAll]);
  Result := StringReplace(Result, '(TM)', '', [rfReplaceAll]);
  Result := StringReplace(Result, '(tm)', '', [rfReplaceAll]);
  Result := StringReplace(Result, 'CPU ', '', [rfReplaceAll]);
  Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  Result := Trim(Result);
  if Pos('@', Result) > 0 then
    Result := Trim(Copy(Result, 1, Pos('@', Result) - 1));
end;

function IfStr(Cond: Boolean; const ATrue, AFalse: string): string;
begin
  if Cond then Result := ATrue else Result := AFalse;
end;

{ TStWeekEdit 的 Value：0=空，1=星期一 .. 7=星期日；Delphi DayOfWeek 1=星期日 .. 7=星期六 }
function StWeekDayOf(const ADate: TDateTime): Integer;
begin
  Result := ((DayOfWeek(ADate) + 5) mod 7) + 1;
end;

function CardRowOf(const ALbl, AVal, ASub: string): string;
begin
  Result := Trim(ALbl) + ' : ' + Trim(AVal);
  if Trim(ASub) <> '' then
    Result := Result + '  ·  ' + Trim(ASub);
end;

function PageNameOfTag(Tag: Integer): string;
begin
  case Tag of
    0: Result := '概览';
    1: Result := '实时监控';
    -1: Result := '关于';
  else
    Result := '详细信息';
  end;
end;

function GridPropsText(G: TW11PropertyGrid): string;
var
  i: Integer;
  P: TW11GridProperty;
  CurCat: string;
begin
  Result := '';
  CurCat := '';
  if G = nil then Exit;
  for i := 0 to G.Properties.Count - 1 do
  begin
    P := TW11GridProperty(G.Properties.Items[i]);
    if P.Category <> CurCat then
    begin
      if Result <> '' then Result := Result + #13#10;
      CurCat := P.Category;
      if CurCat <> '' then Result := Result + '[' + CurCat + ']' + #13#10;
    end;
    Result := Result + P.Name + ' : ' + P.Value + #13#10;
  end;
end;

function FirstLineOf(const S: string): string;
var
  P: Integer;
begin
  P := Pos(#13#10, S);
  if P > 0 then Result := Copy(S, 1, P - 1) else Result := S;
  if Length(Result) > 60 then Result := Copy(Result, 1, 60) + '…';
end;

function OrDash(const S: string): string;
begin
  if Trim(S) = '' then Result := '未获取' else Result := Trim(S);
end;

function NavIconFor(const Key: string): Integer;
begin
  if Key = 'system' then Result := Ord(icoGlobe)
  else if Key = 'board' then Result := Ord(icoSettings)
  else if Key = 'cpu' then Result := Ord(icoLightbulb)
  else if Key = 'memory' then Result := Ord(icoFolder)
  else if Key = 'gpu' then Result := Ord(icoCamera)
  else if Key = 'storage' then Result := Ord(icoDocument)
  else if Key = 'network' then Result := Ord(icoWifi)
  else if Key = 'battery' then Result := Ord(icoClock)
  else if Key = 'peripheral' then Result := Ord(icoLink)
  else if Key = 'sensors' then Result := Ord(icoFilter)
  else Result := Ord(icoInfo);
end;

function ShortNicName(const S: string): string;
var
  P: Integer;
begin
  P := Pos(' · ', S);
  if P > 0 then
    Result := Copy(S, 1, P - 1)
  else
    Result := S;
end;

function Utf8Of(const S: string): string;
var
  W: WideString;
  N: Integer;
begin
  if S = '' then
  begin
    Result := '';
    Exit;
  end;
  W := S;
  N := WideCharToMultiByte(CP_UTF8, 0, PWideChar(W), Length(W), nil, 0, nil, nil);
  SetLength(Result, N);
  if N > 0 then
    WideCharToMultiByte(CP_UTF8, 0, PWideChar(W), Length(W), @Result[1], N, nil, nil);
end;

procedure SetBar(PB: TW11ProgressBar; Posi: Integer);
begin
  if Posi < 0 then Posi := 0;
  if Posi > 100 then Posi := 100;
  PB.Position := Posi;
  if Posi >= 90 then
    PB.ProgressState := wpError
  else if Posi >= 75 then
    PB.ProgressState := wpPaused
  else
    PB.ProgressState := wpNormal;
end;

{ ---------------------------- 窗体生命周期 ---------------------------- }

procedure TfrmMain.FormCreate(Sender: TObject);
var
  It: TW11Item;
begin
  W11ThemeManager.Mode := tmLight;
  DoubleBuffered := True;

  FAlias := '我的工作站';
  { 硬件静态档案默认 60 秒才重新全量采集一次：WMI 全量采集耗时数秒，间隔过短会明显抬高 CPU }
  FIntervalSec := 60;
  FAutoRefresh := True;
  FSecondsSinceFull := 0;
  FGpuTick := 0;
  FNavBuilt := False;
  FBusyFull := False;
  FUpdatingNav := False;
  FChartReady := False;
  FLayoutReady := False;

  Color := ClrPageBg;
  pnlMain.Color := ClrPageBg;
  pnlSide.Color := ClrPageBg;
  pnlOverview.Color := ClrPageBg;
  pnlLive.Color := ClrPageBg;
  pnlDetail.Color := ClrPageBg;

  lblTitle.Caption := AppCaption;
  lblTitle.TextStyle := txSubtitle;
  lblTitle.Foreground := tcPrimary;
  lblSubTitle.Caption := '本机硬件档案与实时监控 · 离线采集 · 不加载驱动';
  lblSubTitle.TextStyle := txCaption;
  lblSubTitle.Foreground := tcSecondary;
  lblTopStat.Caption := '正在初始化…';
  lblTopStat.TextStyle := txBodyStrong;
  lblTopStat.Foreground := tcAccent;
  lblTopStat.Alignment := taRightJustify;

  { 左侧导航：固定两项 + 底部分隔线与“关于”；快照到达后再插入各硬件分类 }
  FUpdatingNav := True;
  nav.Items.BeginUpdate;
  try
    It := nav.Items.Add;
    It.Caption := '概览';
    It.Description := '硬件摘要与实时概览';
    It.Icon := Ord(icoHome);
    It.Tag := 0;
    It := nav.Items.Add;
    It.Caption := '实时监控';
    It.Description := 'CPU / 内存 / 磁盘 / 网络';
    It.Icon := Ord(icoClock);
    It.Tag := 1;
    It := nav.Items.Add;
    It.Separator := True;
    It.Group := igSecondary;
    It.Tag := -2;
    It := nav.Items.Add;
    It.Caption := '关于';
    It.Description := '程序信息与版本';
    It.Icon := Ord(icoInfo);
    It.Group := igSecondary;
    It.Tag := -1;
  finally
    nav.Items.EndUpdate;
  end;
  nav.ItemIndex := 0;
  FUpdatingNav := False;

  InitSide;
  InitAbout;
  InitPageMenu;
  InitStatusBar;

  FLive := THwLive.Create;
  FSampler := TLiveSampler.Create;
  FWorker := THwWorker.Create(Handle);

  timer.Interval := 1000;
  timer.Enabled := True;

  { 窗口最小尺寸：保证主面板两列卡片与右侧控制面板完整显示 }
  Constraints.MinWidth := 1100;
  Constraints.MinHeight := 720;
  FLayoutReady := True;
  LayoutAll;
  Application.OnMessage := AppMessage;
end;

procedure TfrmMain.FormResize(Sender: TObject);
begin
  LayoutAll;
end;

procedure TfrmMain.InitSide;
begin
  lblSideTitle.Caption := '控制面板';
  lblSideTitle.TextStyle := txSubtitle;
  lblSideTitle.Foreground := tcPrimary;
  lblSideSub.Caption := '刷新、导出与设备标识';
  lblSideSub.TextStyle := txCaption;
  lblSideSub.Foreground := tcSecondary;

  lblIntTitle.Caption := '自动刷新间隔';
  lblIntTitle.TextStyle := txCaption;
  lblIntTitle.Foreground := tcSecondary;

  cbInterval.Items.Clear;
  cbInterval.Items.Add('5 秒');
  cbInterval.Items.Add('10 秒');
  cbInterval.Items.Add('30 秒');
  cbInterval.Items.Add('60 秒');
  cbInterval.Items.Add('5 分钟');
  cbInterval.Items.Add('10 分钟');
  cbInterval.Items.Add('不刷新');
  cbInterval.ItemIndex := 3;

  swAuto.Caption := '自动刷新';
  swAuto.IsOn := True;
  swAuto.OnText := '开';
  swAuto.OffText := '关';

  { CnPack TCnButton：bcsCustom + bsFlat 实现纯色扁平按钮，替换传统 TButton 的渐变外观 }
  btnRefresh.Caption := '立即刷新';
  btnRefresh.BtnColorStyle := bcsCustom;
  btnRefresh.ModernBtnStyle := bsFlat;
  btnRefresh.RoundCorner := False;
  btnRefresh.Color := ClrAccent;
  btnRefresh.LightColor := ClrAccent;
  btnRefresh.ShadowColor := ClrAccentDark;
  btnRefresh.HotTrackColor := ClrAccentDark;
  btnRefresh.DownColor := $00B83E12;
  btnRefresh.Font.Name := 'Microsoft YaHei UI';
  btnRefresh.Font.Height := -13;
  btnRefresh.Font.Color := clWhite;
  btnRefresh.Font.Style := [fsBold];

  btnCopyPage.Caption := '复制本页';
  btnCopyPage.Kind := bkStandard;
  btnCopy.Caption := '复制完整报告';
  btnCopy.Kind := bkStandard;
  btnExport.Caption := '导出报告文件';
  btnExport.Kind := bkAccent;

  lblAliasTitle.Caption := '设备别名（写入报告）';
  lblAliasTitle.TextStyle := txCaption;
  lblAliasTitle.Foreground := tcSecondary;
  edAlias.Text := FAlias;
  edAlias.Font.Color := clBlack;

  lblTimeTitle.Caption := '当前日期 · 星期 · 时间';
  lblTimeTitle.TextStyle := txCaption;
  lblTimeTitle.Foreground := tcSecondary;

  { 当前日期 / 星期 / 时间：使用 StControls 的日期、星期、时间编辑控件；
    三者均为只读时钟显示，右键菜单通过 OnSegmentMenuPopup 拦截不弹出 }
  teDate.Font.Name := 'Consolas';
  teDate.Font.Height := -12;
  teDate.TabStop := False;
  teWeek.Font.Name := 'Microsoft YaHei UI';
  teWeek.Font.Height := -12;
  teWeek.TabStop := False;
  teTime.Font.Name := 'Consolas';
  teTime.Font.Height := -12;
  teTime.TabStop := False;
  { 三个时钟仅作展示：StControls 的 ReadOnly 禁止键盘/鼠标改写，切走焦点 }
  teDate.ReadOnly := True;
  teWeek.ReadOnly := True;
  teTime.ReadOnly := True;
  teDate.Value := FormatDateTime('yyyy-mm-dd', Now);
  teWeek.Value := IntToStr(StWeekDayOf(Now));
  teTime.Value := FormatDateTime('hh:mm:ss,zzz', Now);

  lblStatTitle.Caption := '采集状态';
  lblStatTitle.TextStyle := txCaption;
  lblStatTitle.Foreground := tcSecondary;
  lblStat1.Caption := '等待采集';
  lblStat1.TextStyle := txBodyStrong;
  lblStat1.Foreground := tcPrimary;
  lblStat2.Caption := '—';
  lblStat2.TextStyle := txCaption;
  lblStat2.Foreground := tcSecondary;
  lblStat3.Caption := '—';
  lblStat3.TextStyle := txCaption;
  lblStat3.Foreground := tcSecondary;

  lblSideNote.Caption := 'WMI 档案 + 原生 API 实时采样；不加载驱动，无运行库依赖。';
  lblSideNote.TextStyle := txCaption;
  lblSideNote.Foreground := tcTertiary;
  lblSideNote.WordWrap := True;

  { 概览页与实时页的文本 }
  lbl1.Caption := 'CPU 使用率';
  lbl2.Caption := '内存';
  lbl3.Caption := '显卡 GPU';
  lbl4.Caption := '存储设备';
  lbl5.Caption := '网络下行';
  lbl6.Caption := '电池与温度';
  val1.Caption := '--';
  val2.Caption := '--';
  val3.Caption := '--';
  val4.Caption := '--';
  val5.Caption := '--';
  val6.Caption := '--';
  val1.TextStyle := txTitle;
  val2.TextStyle := txTitle;
  val3.TextStyle := txTitle;
  val4.TextStyle := txTitle;
  val5.TextStyle := txTitle;
  val6.TextStyle := txTitle;
  val1.Foreground := tcPrimary;
  val2.Foreground := tcPrimary;
  val3.Foreground := tcPrimary;
  val4.Foreground := tcPrimary;
  val5.Foreground := tcPrimary;
  val6.Foreground := tcPrimary;
  sub1.Caption := '正在读取处理器信息…';
  sub2.Caption := '正在读取内存信息…';
  sub3.Caption := '正在读取显卡信息…';
  sub4.Caption := '正在读取存储设备…';
  sub5.Caption := '正在读取网络适配器…';
  sub6.Caption := '正在读取温度传感器…';
  pb5.Visible := False;

  lblSumTitle.Caption := '系统概览';
  lblSumTitle.TextStyle := txBodyStrong;
  lblSumOs.Caption := '操作系统  正在读取…';
  lblSumBoard.Caption := '主    板  正在读取…';
  lblSumBios.Caption := '固    件  正在读取…';
  lblSumNet.Caption := '主 网 卡  正在读取…';
  lblSparkTitle.Caption := 'CPU 占用 · 最近 30 秒';

  info.Title := '正在采集硬件信息';
  info.Message := '后台线程正在通过 WMI 读取硬件档案，界面保持可操作…';
  info.Severity := isInformational;
  info.Closable := False;

  lblLiveTitle.Caption := '实时趋势';
  lblLiveTitle.TextStyle := txSubtitle;
  lblLiveTitle.Foreground := tcPrimary;
  lblLiveSub.Caption := '最近 30 秒 · 横轴为距当前的秒数（0 = 现在）· 纵轴单位 %';
  lblLiveSub.TextStyle := txCaption;
  lblLiveSub.Foreground := tcSecondary;

  lblL1.Caption := 'CPU 使用率';
  lblL2.Caption := '内存使用率';
  lblL3.Caption := '磁盘读取';
  lblL4.Caption := '网络下行';
  valL1.Caption := '—';
  valL2.Caption := '—';
  valL3.Caption := '—';
  valL4.Caption := '—';
  valL1.TextStyle := txSubtitle;
  valL2.TextStyle := txSubtitle;
  valL3.TextStyle := txSubtitle;
  valL4.TextStyle := txSubtitle;
  valL1.Foreground := tcPrimary;
  valL2.Foreground := tcPrimary;
  valL3.Foreground := tcPrimary;
  valL4.Foreground := tcPrimary;
  subL1.Caption := '每秒刷新';
  subL2.Caption := '—';
  subL3.Caption := '写入 —';
  subL4.Caption := '上行 —';

  infoLive.Title := '实时指标不经过 WMI';
  infoLive.Message := 'CPU / 内存 / 磁盘 / 网络由 API 直读，GPU 由 PDH 采样。';
  infoLive.Severity := isInformational;
  infoLive.Closable := False;

  lblLiveHint.Caption := '温度类指标受固件与驱动限制：本程序不加载内核驱动，CPU / GPU 温度显示为“不可用”，磁盘温度在 WMI 可靠性计数器可用时自动显示。';
  lblLiveHint.TextStyle := txCaption;
  lblLiveHint.Foreground := tcTertiary;
  lblLiveHint.WordWrap := True;

  lblDetTitle.Caption := '详细信息';
  lblDetTitle.TextStyle := txSubtitle;
  lblDetTitle.Foreground := tcPrimary;
  lblDetSub.Caption := '请选择左侧分类';
  lblDetSub.TextStyle := txCaption;
  lblDetSub.Foreground := tcSecondary;

  grid.ShowBorder := False;
  grid.ShowDescription := False;
  grid.NameWidth := 232;
  grid.Radius := 0;
  grid.Surface := sfTransparent;

  { 最后再挂事件，避免初始化阶段触发 }
  cbInterval.OnChange := cbIntervalChange;
  swAuto.OnChange := swAutoChange;
  btnRefresh.OnClick := btnRefreshClick;
  btnCopyPage.OnClick := btnCopyPageClick;
  btnCopy.OnClick := btnCopyClick;
  btnExport.OnClick := btnExportClick;
  edAlias.OnCommit := edAliasCommit;
  teDate.OnSegmentMenuPopup := teDateMenu;
  teWeek.OnSegmentMenuPopup := teWeekMenu;
  teTime.OnSegmentMenuPopup := teTimeMenu;
  nav.OnChange := navChange;
end;

{ 让日期 / 星期 / 时间控件的右键分段菜单不弹出：仅把 Handled 置 True }
procedure TfrmMain.teDateMenu(Sender: TObject; Menu: TPopupMenu; X, Y: Integer;
  var Handled: Boolean);
begin
  Handled := True;
end;

procedure TfrmMain.teWeekMenu(Sender: TObject; Menu: TPopupMenu; X, Y: Integer;
  var Handled: Boolean);
begin
  Handled := True;
end;

procedure TfrmMain.teTimeMenu(Sender: TObject; Menu: TPopupMenu; X, Y: Integer;
  var Handled: Boolean);
begin
  Handled := True;
end;

procedure TfrmMain.InitPageMenu;
begin
  FPageMenu := TPopupMenu.Create(Self);
  FmiCopyRow := TMenuItem.Create(FPageMenu);
  FmiCopyRow.Caption := '复制当前行';
  FmiCopyRow.OnClick := miCopyRowClick;
  FmiCopyPage := TMenuItem.Create(FPageMenu);
  FmiCopyPage.Caption := '复制当前页';
  FmiCopyPage.OnClick := miCopyPageClick;
  FPageMenu.Items.Add(FmiCopyRow);
  FPageMenu.Items.Add(FmiCopyPage);
  try
    FPageMenu.AutoHotkeys := maManual;
  except
  end;
  FMenuTimer := TTimer.Create(Self);
  FMenuTimer.Interval := 70;
  FMenuTimer.Enabled := False;
  FMenuTimer.OnTimer := MenuTimerTimer;
  FMenuRowText := '';
end;

procedure TfrmMain.MenuTimerTimer(Sender: TObject);
var
  Tag: Integer;
begin
  FMenuTimer.Enabled := False;
  if csDestroying in ComponentState then Exit;
  Tag := HitPageTag(FMenuPoint);
  if Tag = -99 then Exit;
  FMenuRowText := BuildRowTextAt(Tag, FMenuPoint);
  FmiCopyRow.Enabled := FMenuRowText <> '';
  FmiCopyRow.Caption := '复制当前行';
  try
    FPageMenu.Popup(FMenuPoint.X, FMenuPoint.Y);
  except
  end;
end;

procedure TfrmMain.InitAbout;
var
  P: TW11GridProperty;

  procedure AddRow(const ACat, AName, AValue: string);
  begin
    P := gridAbout.Properties.Add;
    P.Category := ACat;
    P.Name := AName;
    P.Value := AValue;
    P.ReadOnly := True;
    P.Hint := AValue;
  end;

begin
  lblAbtTitle.Caption := '关于本软件';
  lblAbtTitle.TextStyle := txSubtitle;
  lblAbtTitle.Foreground := tcPrimary;
  lblAbtSub.Caption := AppCaption + '  ·  版本 ' + AppVersion + '  ·  Delphi 7 原生 VCL';
  lblAbtSub.TextStyle := txCaption;
  lblAbtSub.Foreground := tcSecondary;
  lblAbtIntro.Caption :=
    '一个约 0.97 MB 的单文件硬件档案与实时监控工具：离线采集 10 大类硬件信息，每秒刷新实时指标（不受自动刷新间隔影响），支持 7 档刷新、复制本页、右键菜单与报告导出。';
  lblAbtIntro.TextStyle := txBody;
  lblAbtIntro.Foreground := tcPrimary;
  lblAbtIntro.WordWrap := True;

  gridAbout.ShowBorder := False;
  gridAbout.ShowDescription := False;
  gridAbout.ShowHint := True;
  gridAbout.NameWidth := 200;
  gridAbout.Radius := 0;
  gridAbout.Surface := sfTransparent;

  gridAbout.Properties.BeginUpdate;
  try
    gridAbout.Properties.Clear;
    AddRow('程序信息', '软件名称', AppName);
    AddRow('程序信息', '版本', AppVersion + '（文件版本 1.0.0.0）');
    AddRow('程序信息', '程序体积', '约 0.97 MB（约 990 KB，单个 EXE）');
    AddRow('程序信息', '编译环境', 'Borland Delphi 7（dcc32 15.0，VCL）');
    AddRow('程序信息', '界面组件', 'W11 Components · CnPack · StControls');
    AddRow('程序信息', '运行依赖', '仅 Windows 系统 DLL；无需 .bpl / .NET / VC++ 运行库');
    AddRow('程序信息', '运行环境', 'Windows 10 / 11，32 / 64 位系统，普通用户权限');
    AddRow('程序信息', '刷新间隔', '5/10/30/60 秒，5/10 分钟，不刷新');

    AddRow('核心优势', '体积小巧', '完整功能打包为单个约 0.97 MB 的绿色 EXE');
    AddRow('核心优势', '零依赖', '组件静态链接，目标机器无需安装运行库或 BPL');
    AddRow('核心优势', '信息全面', '10 大类、441 项硬件档案');
    AddRow('核心优势', '采集轻快', 'WMI 精简列 + Win32 API + PDH，后台线程采集');
    AddRow('核心优势', '安全克制', '不加载驱动、不联网、不上传数据');
    AddRow('核心优势', '实时监控', '每秒采样，不受自动刷新间隔影响');
    AddRow('核心优势', '刷新灵活', '5 秒至 10 分钟多档，可选“不刷新”仅保留实时刷新');
    AddRow('核心优势', '报告能力', '复制当前行 / 当前页 / 完整报告，导出 UTF-8 报告');
    AddRow('核心优势', '现代界面', '卡片式界面，响应式布局（最小 1100×720），含关于页');
    AddRow('核心优势', '滚轮顺手', '属性表与关于页支持鼠标滚轮；日期/星期/时间只读展示');

    AddRow('隐私与声明', '数据来源', 'WMI / CIM、Win32 API、PDH 计数器、注册表只读');
    AddRow('隐私与声明', '网络访问', '不发起任何网络请求，完全离线');
    AddRow('隐私与声明', '本地写入', '仅主动复制 / 导出时写剪贴板或用户指定文件');
    AddRow('隐私与声明', '参考与致谢', 'LiteMonitor；W11 Components、CnPack、StControls');
    AddRow('隐私与声明', '版权说明', '本地离线工具，仅供学习与个人使用；组件遵循各自许可');
  finally
    gridAbout.Properties.EndUpdate;
  end;
  gridAbout.Invalidate;
end;

procedure TfrmMain.InitStatusBar;
begin
  sb.SimplePanel := False;
  sb.ShowTopLine := True;
  sb.ShowSeparators := True;
  FSBStatus := sb.Panels.Add;
  FSBStatus.Text := '就绪';
  FSBStatus.Width := 340;
  FSBCollect := sb.Panels.Add;
  FSBCollect.Text := '采集：等待中';
  FSBCollect.Width := 230;
  FSBPerf := sb.Panels.Add;
  FSBPerf.Text := '条目：—';
  FSBPerf.Width := 250;
  FSBGpu := sb.Panels.Add;
  FSBGpu.Text := 'GPU：等待采样';
  FSBGpu.Width := 220;
end;

procedure TfrmMain.FormShow(Sender: TObject);
begin
  InitChart;
  UpdateLiveUI;
  if not FBusyFull then RequestRefresh;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  Application.OnMessage := nil;
  timer.Enabled := False;
  if FWorker <> nil then
  begin
    FWorker.Shutdown;
    FWorker.Free;
    FWorker := nil;
  end;
  FSampler.Free;
  FLive.Free;
  FSnap.Free;
end;

procedure TfrmMain.InitChart;
var
  i: Integer;
  S: string;
begin
  if FChartReady then Exit;
  chart.Kind := ckLine;
  chart.AutoScale := False;
  chart.Minimum := 0;
  chart.Maximum := 100;
  chart.ShowGrid := True;
  chart.ShowLegend := True;

  FSeriesCpu := chart.Series.Add;
  FSeriesCpu.Caption := 'CPU %';
  FSeriesCpu.Color := ClrAccent;
  FSeriesCpu.Data := HistToStr(FHistCpu);
  FSeriesMem := chart.Series.Add;
  FSeriesMem.Caption := '内存 %';
  FSeriesMem.Color := ClrGreen;
  FSeriesMem.Data := HistToStr(FHistMem);

  S := '';
  for i := 0 to High(FHistCpu) do
  begin
    if i > 0 then S := S + ',';
    S := S + IntToStr(High(FHistCpu) - i);
  end;
  chart.Categories.CommaText := S;

  spark.AutoScale := False;
  spark.Minimum := 0;
  spark.Maximum := 100;
  spark.Color := ClrAccent;
  spark.ShowLastPoint := True;
  FChartReady := True;
end;

{ ---------------------------- 后台消息 ---------------------------- }

procedure TfrmMain.WMHwFullReady(var Msg: TMessage);
begin
  OnSnapshotReady;
end;

procedure TfrmMain.WMHwGpuReady(var Msg: TMessage);
begin
  OnGpuReady;
end;

procedure TfrmMain.OnSnapshotReady;
var
  Snap: THwSnapshot;
  Sec: THwSection;
begin
  if FWorker = nil then Exit;
  Snap := FWorker.TakeFull;
  if Snap = nil then Exit;
  FBusyFull := False;
  FSnap.Free;
  FSnap := Snap;

  FSampler.SetPhysicalNics(FSnap.PhysicalNics);
  FLive.PrepareForSnapshot(FSnap);
  FSampler.ResetBase;
  FSecondsSinceFull := 0;

  if not FNavBuilt then
    RebuildNav;
  UpdateStaticUI;

  Sec := CurrentSection;
  if Sec <> nil then
    FillGrid(Sec);

  lblStat1.Caption := '采集完成';
  lblStat2.Caption := Format('%d 项 · %d 类 · 耗时 %d ms',
    [FSnap.TotalRows, FSnap.Sections.Count, FSnap.CollectMs]);
  lblStat3.Caption := '快照时间 ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', FSnap.BuiltAt);

  FSBCollect.Text := Format('采集耗时 %d ms', [FSnap.CollectMs]);
  FSBPerf.Text := Format('信息条目 %d 项 · %d 类', [FSnap.TotalRows, FSnap.Sections.Count]);
  FSBGpu.Text := Format('磁盘 %d · 物理网卡 %d', [FSnap.DiskCount, FSnap.NetPhysicalCount]);
  SetStatus('快照已更新 ' + FormatDateTime('hh:nn:ss', FSnap.BuiltAt));

  if FSnap.ErrorText <> '' then
    SetInfo('采集完成（部分降级）',
      Format('已获取 %d 项，耗时 %d ms；%s', [FSnap.TotalRows, FSnap.CollectMs, FSnap.ErrorText]), 2)
  else
    SetInfo('采集完成',
      Format('已采集 %d 项 / %d 类，耗时 %d ms · WMI + Win32 API',
        [FSnap.TotalRows, FSnap.Sections.Count, FSnap.CollectMs]), 1);

  TrimWorkingSet;
  UpdateLiveUI;
end;

procedure TfrmMain.OnGpuReady;
var
  GS: TGpuSample;
begin
  if FWorker = nil then Exit;
  if FWorker.TakeGpu(GS) then
  begin
    if GS.Valid then
    begin
      FLive.GpuValid := True;
      FLive.GpuUsage := GS.Usage;
      FLive.GpuMemUsedMB := GS.MemUsedMB;
    end
    else
    begin
      FLive.GpuValid := False;
      FLive.GpuUsage := -1;
      FLive.GpuMemUsedMB := -1;
    end;
    UpdateLiveUI;
  end;
end;

{ ---------------------------- 界面刷新 ---------------------------- }

procedure TfrmMain.UpdateStaticUI;
begin
  if FSnap = nil then Exit;
  lblSubTitle.Caption := '本机硬件档案与实时监控 · ' + OrDash(FSnap.OsCaption);
  lblSumOs.Caption := '操作系统  ' + OrDash(FSnap.OsCaption);
  lblSumBoard.Caption := '主    板  ' + OrDash(FSnap.BoardName);
  lblSumBios.Caption := '固    件  ' + OrDash(FSnap.BiosText);
  if FSnap.PrimaryNicDesc <> '' then
    lblSumNet.Caption := '主 网 卡  ' + ShortNetDesc(FSnap.PrimaryNicDesc) + ' · ' + FormatLinkSpeed(FSnap.PrimaryNicMbps)
  else
    lblSumNet.Caption := '主 网 卡  未发现物理网卡';
end;

procedure TfrmMain.PushHistory;
var
  i: Integer;
begin
  for i := 0 to High(FHistCpu) - 1 do
  begin
    FHistCpu[i] := FHistCpu[i + 1];
    FHistMem[i] := FHistMem[i + 1];
  end;
  if FLive.CpuUsage >= 0 then
    FHistCpu[High(FHistCpu)] := FLive.CpuUsage
  else
    FHistCpu[High(FHistCpu)] := 0;
  FHistMem[High(FHistMem)] := FLive.MemUsage;
end;

procedure TfrmMain.UpdateChart;
begin
  if not FChartReady then Exit;
  if FSeriesCpu <> nil then
    FSeriesCpu.Data := HistToStr(FHistCpu);
  if FSeriesMem <> nil then
    FSeriesMem.Data := HistToStr(FHistMem);
  spark.Data := HistToStr(FHistCpu);
end;

procedure TfrmMain.UpdateLiveUI;
var
  Tmp, TempTxt, GpuTxt, CpuTxt: string;
  VolPct: Integer;
  NowStr: string;
begin
  if FLive = nil then Exit;
  NowStr := FormatDateTime('hh:nn:ss', Now);

  { CPU 卡片 }
  if FLive.CpuUsage >= 0 then
  begin
    CpuTxt := Format('%d%%', [FLive.CpuUsage]);
    val1.Caption := CpuTxt;
    SetBar(pb1, FLive.CpuUsage);
  end
  else
  begin
    CpuTxt := '采样中';
    val1.Caption := '--';
  end;
  if FSnap <> nil then
  begin
    Tmp := Format('%s · %d 核 %d 线程', [ShortCpuName(FSnap.CpuName), FSnap.CpuCores, FSnap.CpuThreads]);
    sub1.Caption := Tmp;
  end;

  { 内存卡片 }
  if FLive.MemTotalMB > 0 then
  begin
    val2.Caption := Format('%d%%', [FLive.MemUsage]);
    SetBar(pb2, FLive.MemUsage);
    sub2.Caption := Format('已用 %.1f / %.1f GB · 可用 %.1f GB', [
      (FLive.MemTotalMB - FLive.MemAvailMB) / 1024,
      FLive.MemTotalMB / 1024,
      FLive.MemAvailMB / 1024]);
  end;

  { GPU 卡片 }
  if FSnap <> nil then
  begin
    GpuTxt := ShortGpuName(FSnap.GpuName);
    if GpuTxt = '' then GpuTxt := '未检测到显示适配器';
    if FSnap.GpuVramMB > 0 then
      GpuTxt := GpuTxt + ' · ' + FormatBytes(FSnap.GpuVramMB * 1024 * 1024);
    if FLive.GpuValid and (FLive.GpuUsage >= 0) then
    begin
      val3.Caption := Format('%d%%', [FLive.GpuUsage]);
      SetBar(pb3, FLive.GpuUsage);
      if FLive.GpuMemUsedMB >= 0 then
        GpuTxt := GpuTxt + Format(' · 占用 %d MB', [FLive.GpuMemUsedMB]);
    end
    else
    begin
      val3.Caption := '不可用';
      pb3.Position := 0;
      pb3.ProgressState := wpNormal;
    end;
    sub3.Caption := GpuTxt;
  end;

  { 存储卡片 }
  if FSnap <> nil then
  begin
    val4.Caption := FormatBytes(FSnap.DiskTotalBytes);
    if FSnap.VolumeTotalBytes > 0 then
      VolPct := Round(FSnap.VolumeUsedBytes * 100 / FSnap.VolumeTotalBytes)
    else
      VolPct := 0;
    SetBar(pb4, VolPct);
    sub4.Caption := Format('%d 块盘 · %d SSD / %d HDD · %d 卷 · 已用 %d%%',
      [FSnap.DiskCount, FSnap.DiskSsdCount, FSnap.DiskHddCount, FSnap.VolumeCount, VolPct]);
  end;

  { 网络卡片 }
  val5.Caption := FormatSpeed(FLive.NetDownBps);
  if FSnap <> nil then
    sub5.Caption := '上行 ' + FormatSpeed(FLive.NetUpBps) + ' · ' + ShortNicName(OrDash(FSnap.PrimaryNicDesc))
  else
    sub5.Caption := '上行 ' + FormatSpeed(FLive.NetUpBps);

  { 电池与温度卡片 }
  if FSnap <> nil then
  begin
    if FLive.BatPresent and (FLive.BatPct >= 0) then
    begin
      val6.Caption := Format('%d%%', [FLive.BatPct]);
      SetBar(pb6, FLive.BatPct);
    end
    else
    begin
      val6.Caption := '无电池';
      pb6.Position := 0;
      pb6.ProgressState := wpNormal;
    end;
    TempTxt := '';
    if FLive.HasCpuTemp then TempTxt := TempTxt + Format('CPU %.0f°C · ', [FLive.CpuTempC]);
    if FLive.HasGpuTemp then TempTxt := TempTxt + Format('GPU %.0f°C · ', [FLive.GpuTempC]);
    if FLive.HasDiskTemp then TempTxt := TempTxt + Format('磁盘 %.0f°C · ', [FLive.DiskTempC]);
    if TempTxt = '' then
      sub6.Caption := '温度：CPU / GPU / 磁盘均不可用'
    else
      sub6.Caption := Copy(TempTxt, 1, Length(TempTxt) - 3);
  end;

  { 实时监控页 }
  if FLive.CpuUsage >= 0 then valL1.Caption := Format('%d%%', [FLive.CpuUsage]) else valL1.Caption := '—';
  if FLive.MemUsage >= 0 then valL2.Caption := Format('%d%%', [FLive.MemUsage]) else valL2.Caption := '—';
  valL3.Caption := FormatSpeed(FLive.DiskReadBps);
  subL3.Caption := '写入 ' + FormatSpeed(FLive.DiskWriteBps);
  valL4.Caption := FormatSpeed(FLive.NetDownBps);
  subL4.Caption := '上行 ' + FormatSpeed(FLive.NetUpBps);
  if FLive.MemTotalMB > 0 then
    subL2.Caption := '可用 ' + FormatBytes(FLive.MemAvailMB * 1024 * 1024)
  else
    subL2.Caption := '—';
  if FLive.CpuCurMHz > 0 then
    subL1.Caption := Format('%.2f GHz · 每秒采样', [FLive.CpuCurMHz / 1000])
  else
    subL1.Caption := '每秒采样';

  lblTopStat.Caption := Format('CPU %s   内存 %d%%   %s', [CpuTxt, FLive.MemUsage, NowStr]);
  teDate.Value := FormatDateTime('yyyy-mm-dd', Now);
  teWeek.Value := IntToStr(StWeekDayOf(Now));
  teTime.Value := FormatDateTime('hh:mm:ss,zzz', Now);

  PushHistory;
  UpdateChart;
end;

{ ---------------------------- 导航与详情 ---------------------------- }

function TfrmMain.CurrentPageTag: Integer;
var
  It: TW11Item;
begin
  Result := 0;
  if (nav = nil) or (nav.Items.Count = 0) then Exit;
  if (nav.ItemIndex < 0) or (nav.ItemIndex >= nav.Items.Count) then Exit;
  It := nav.Items[nav.ItemIndex];
  if It.Separator then Exit;
  Result := It.Tag;
end;

procedure TfrmMain.RebuildNav;
var
  i, CurTag, NewIdx, k: Integer;
  It: TW11Item;
  Sec: THwSection;
begin
  if (FSnap = nil) or FNavBuilt then Exit;
  FNavBuilt := True;
  CurTag := CurrentPageTag;
  FUpdatingNav := True;
  try
    nav.Items.BeginUpdate;
    try
      nav.Items.Clear;
      It := nav.Items.Add;
      It.Caption := '概览';
      It.Description := '硬件摘要与实时概览';
      It.Icon := Ord(icoHome);
      It.Tag := 0;
      It := nav.Items.Add;
      It.Caption := '实时监控';
      It.Description := 'CPU / 内存 / 磁盘 / 网络';
      It.Icon := Ord(icoClock);
      It.Tag := 1;
      for i := 0 to FSnap.Sections.Count - 1 do
      begin
        Sec := THwSection(FSnap.Sections[i]);
        It := nav.Items.Add;
        It.Caption := Sec.Title;
        It.Description := Sec.Subtitle;
        It.Icon := NavIconFor(Sec.Key);
        It.Tag := i + 2;
      end;
      It := nav.Items.Add;
      It.Separator := True;
      It.Group := igSecondary;
      It.Tag := -2;
      It := nav.Items.Add;
      It.Caption := '关于';
      It.Description := '程序信息与版本';
      It.Icon := Ord(icoInfo);
      It.Group := igSecondary;
      It.Tag := -1;
    finally
      nav.Items.EndUpdate;
    end;
    NewIdx := 0;
    for k := 0 to nav.Items.Count - 1 do
      if (not nav.Items[k].Separator) and (nav.Items[k].Tag = CurTag) then
      begin
        NewIdx := k;
        Break;
      end;
    nav.ItemIndex := NewIdx;
  finally
    FUpdatingNav := False;
  end;
end;

function TfrmMain.CurrentSection: THwSection;
var
  Tag, Idx: Integer;
begin
  Result := nil;
  if FSnap = nil then Exit;
  Tag := CurrentPageTag;
  if Tag < 2 then Exit;
  Idx := Tag - 2;
  if (Idx >= 0) and (Idx < FSnap.Sections.Count) then
    Result := THwSection(FSnap.Sections[Idx]);
end;

procedure TfrmMain.FillGrid(Sec: THwSection);
var
  i, j, n: Integer;
  G: THwGroup;
  R: THwRow;
  P: TW11GridProperty;
begin
  if Sec = nil then Exit;
  lblDetTitle.Caption := Sec.Title;
  n := 0;
  grid.Properties.BeginUpdate;
  try
    grid.Properties.Clear;
    for i := 0 to Sec.GroupCount - 1 do
    begin
      G := Sec[i];
      for j := 0 to G.RowCount - 1 do
      begin
        R := G[j];
        P := grid.Properties.Add;
        P.Category := G.Name;
        P.Name := R.Name;
        if Trim(R.Value) = '' then
          P.Value := '—'
        else
          P.Value := R.Value;
        P.ReadOnly := True;
        P.Hint := R.Hint;
        Inc(n);
      end;
    end;
  finally
    grid.Properties.EndUpdate;
  end;
  lblDetSub.Caption := Format('%s  ·  %d 项', [Sec.Subtitle, n]);
  grid.Invalidate;
end;

procedure TfrmMain.ShowPage(Index: Integer);
var
  Sec: THwSection;
begin
  { Index 为导航项 Tag：0=概览，1=实时监控，-1=关于，>=2=硬件分类（Index-2） }
  pnlOverview.Visible := Index = 0;
  pnlLive.Visible := Index = 1;
  pnlAbout.Visible := Index = -1;
  pnlDetail.Visible := Index >= 2;
  if Index = 1 then
    UpdateChart;
  if Index >= 2 then
  begin
    Sec := CurrentSection;
    if Sec <> nil then
      FillGrid(Sec)
    else
    begin
      lblDetTitle.Caption := '详细信息';
      lblDetSub.Caption := '正在等待硬件采集完成…';
    end;
  end;
  LayoutAll;
end;

procedure TfrmMain.navChange(Sender: TObject);
begin
  if FUpdatingNav then Exit;
  ShowPage(CurrentPageTag);
end;

{ ---------------------------- 交互事件 ---------------------------- }

procedure TfrmMain.RequestRefresh;
begin
  if (FWorker = nil) or FBusyFull then Exit;
  FBusyFull := True;
  lblStat1.Caption := '正在刷新…';
  SetStatus('正在采集硬件信息…');
  FWorker.RequestFull;
end;

procedure TfrmMain.TimerTimer(Sender: TObject);
begin
  if FSampler = nil then Exit;
  FSampler.Sample(FLive);

  Inc(FGpuTick);
  if FGpuTick >= 3 then
  begin
    FGpuTick := 0;
    if FWorker <> nil then
      FWorker.RequestGpu;
  end;

  if FAutoRefresh and (FIntervalSec > 0) and (not FBusyFull) then
  begin
    Inc(FSecondsSinceFull);
    if FSecondsSinceFull >= FIntervalSec then
    begin
      FSecondsSinceFull := 0;
      RequestRefresh;
    end;
  end;

  UpdateLiveUI;
end;

procedure TfrmMain.cbIntervalChange(Sender: TObject);
begin
  case cbInterval.ItemIndex of
    0: FIntervalSec := 5;
    1: FIntervalSec := 10;
    2: FIntervalSec := 30;
    3: FIntervalSec := 60;
    4: FIntervalSec := 300;
    5: FIntervalSec := 600;
  else
    FIntervalSec := 0;          { 不刷新：关闭全量自动刷新，实时指标仍每秒刷新 }
  end;
  FSecondsSinceFull := 0;
  if FIntervalSec <= 0 then
    SetStatus('自动刷新：不刷新（实时指标仍每秒刷新，可手动立即刷新）')
  else if FIntervalSec >= 60 then
    SetStatus(Format('自动刷新间隔：%d 分钟', [FIntervalSec div 60]))
  else
    SetStatus(Format('自动刷新间隔：%d 秒', [FIntervalSec]));
end;

procedure TfrmMain.swAutoChange(Sender: TObject);
begin
  FAutoRefresh := swAuto.IsOn;
  FSecondsSinceFull := 0;
  if FAutoRefresh then
  begin
    if FIntervalSec <= 0 then
      SetStatus('自动刷新已开启，但间隔为“不刷新”，仅手动刷新')
    else
      SetStatus('已开启自动刷新');
  end
  else
    SetStatus('已暂停自动刷新（实时指标仍在刷新）');
end;

procedure TfrmMain.btnRefreshClick(Sender: TObject);
begin
  RequestRefresh;
end;

procedure TfrmMain.edAliasCommit(Sender: TObject; const NewText: string);
begin
  FAlias := Trim(NewText);
  if FAlias = '' then
  begin
    FAlias := '未命名设备';
    edAlias.Text := FAlias;
  end;
  SetStatus('设备别名已更新：' + FAlias);
end;

function TfrmMain.BuildReportText: string;
begin
  if FSnap = nil then
    Result := AppName + ' v' + AppVersion + #13#10 + '尚未完成硬件采集，请稍后再试。'
  else
    Result := BuildReport(FSnap, FLive, FAlias);
end;

procedure TfrmMain.btnCopyClick(Sender: TObject);
begin
  if FSnap = nil then
  begin
    SetInfo('尚未采集完成', '请等待硬件信息采集完成后再复制报告。', 2);
    Exit;
  end;
  try
    Clipboard.AsText := BuildReportText;
    SetInfo('报告已复制', Format('完整硬件报告（%d 项 + 实时指标）已复制到剪贴板。', [FSnap.TotalRows]), 1);
  except
    on E: Exception do
      SetInfo('复制失败', E.Message, 3);
  end;
end;

procedure TfrmMain.DoExport;
var
  Dlg: TSaveDialog;
  Path, Data: string;
  FS: TFileStream;
begin
  if FSnap = nil then
  begin
    SetInfo('尚未采集完成', '请等待硬件信息采集完成后再导出报告。', 2);
    Exit;
  end;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Title := '导出硬件报告';
    Dlg.Filter := '文本文件 (*.txt)|*.txt|所有文件 (*.*)|*.*';
    Dlg.DefaultExt := 'txt';
    Dlg.Options := [ofOverwritePrompt, ofHideReadOnly, ofPathMustExist];
    Dlg.FileName := Format('HardwareInfo_%s_%s.txt',
      [FSnap.MachineName, FormatDateTime('yyyymmdd_hhnnss', Now)]);
    if not Dlg.Execute then Exit;
    Path := Dlg.FileName;
  finally
    Dlg.Free;
  end;
  try
    Data := Utf8Of(BuildReportText);
    FS := TFileStream.Create(Path, fmCreate);
    try
      FS.WriteBuffer(PAnsiChar(#$EF#$BB#$BF)^, 3);
      if Length(Data) > 0 then
        FS.WriteBuffer(Data[1], Length(Data));
    finally
      FS.Free;
    end;
    SetInfo('报告已导出', '文件已保存为 UTF-8 文本：' + Path, 1);
    SetStatus('已导出报告：' + Path);
  except
    on E: Exception do
      SetInfo('导出失败', E.Message, 3);
  end;
end;

procedure TfrmMain.btnExportClick(Sender: TObject);
begin
  DoExport;
end;

{ ---------------------------- 复制本页与右键菜单 ---------------------------- }

function TfrmMain.BuildPageText(ATag: Integer): string;
var
  NL: string;
const
  CardFmt = '%s : %s';
begin
  NL := #13#10;
  Result := '';
  case ATag of
    0:
      begin
        Result := AppName + ' · 概览' + NL
          + '生成时间 : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + NL
          + '设备别名 : ' + Trim(FAlias) + NL + NL;
        Result := Result + Format(CardFmt, [lbl1.Caption, val1.Caption]) + '  ·  ' + sub1.Caption + NL;
        Result := Result + Format(CardFmt, [lbl2.Caption, val2.Caption]) + '  ·  ' + sub2.Caption + NL;
        Result := Result + Format(CardFmt, [lbl3.Caption, val3.Caption]) + '  ·  ' + sub3.Caption + NL;
        Result := Result + Format(CardFmt, [lbl4.Caption, val4.Caption]) + '  ·  ' + sub4.Caption + NL;
        Result := Result + Format(CardFmt, [lbl5.Caption, val5.Caption]) + '  ·  ' + sub5.Caption + NL;
        Result := Result + Format(CardFmt, [lbl6.Caption, val6.Caption]) + '  ·  ' + sub6.Caption + NL + NL;
        Result := Result + lblSumTitle.Caption + NL
          + lblSumOs.Caption + NL
          + lblSumBoard.Caption + NL
          + lblSumBios.Caption + NL
          + lblSumNet.Caption + NL;
        if FSnap <> nil then
          Result := Result + NL + Format('快照时间 : %s  ·  信息条目 %d 项 / %d 类  ·  采集耗时 %d ms',
            [FormatDateTime('yyyy-mm-dd hh:nn:ss', FSnap.BuiltAt), FSnap.TotalRows,
             FSnap.Sections.Count, FSnap.CollectMs]) + NL;
      end;
    1:
      begin
        Result := AppName + ' · 实时监控' + NL
          + '生成时间 : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + NL + NL;
        Result := Result + Format(CardFmt, [lblL1.Caption, valL1.Caption]) + '  ·  ' + subL1.Caption + NL;
        Result := Result + Format(CardFmt, [lblL2.Caption, valL2.Caption]) + '  ·  ' + subL2.Caption + NL;
        Result := Result + Format(CardFmt, [lblL3.Caption, valL3.Caption]) + '  ·  ' + subL3.Caption + NL;
        Result := Result + Format(CardFmt, [lblL4.Caption, valL4.Caption]) + '  ·  ' + subL4.Caption + NL + NL;
        Result := Result + lblLiveTitle.Caption + NL + lblLiveSub.Caption + NL
          + 'CPU 趋势（最近 30 秒） : ' + HistToStr(FHistCpu) + NL
          + '内存趋势（最近 30 秒） : ' + HistToStr(FHistMem) + NL + NL
          + infoLive.Title + ' : ' + infoLive.Message + NL + NL
          + lblLiveHint.Caption + NL;
      end;
    -1:
      begin
        Result := AppName + ' · 关于' + NL
          + '生成时间 : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + NL + NL
          + lblAbtIntro.Caption + NL + NL
          + GridPropsText(gridAbout);
      end;
  else
    begin
      if FSnap = nil then
      begin
        Result := AppName + ' · 详细信息' + NL + '正在等待硬件采集完成…' + NL;
        Exit;
      end;
      Result := lblDetTitle.Caption + NL + lblDetSub.Caption + NL
        + '快照时间 : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', FSnap.BuiltAt) + NL + NL
        + GridPropsText(grid);
    end;
  end;
end;

function TfrmMain.BuildRowTextAt(ATag: Integer; const SP: TPoint): string;

  function HitCard(Card: TControl): Boolean;
  var
    Local: TPoint;
  begin
    Local := Card.ScreenToClient(SP);
    Result := PtInRect(Card.ClientRect, Local);
  end;

begin
  Result := '';
  if ATag >= 2 then
  begin
    if HitCard(grid) and (grid.Selected <> nil) then
      Result := grid.Selected.Name + ' : ' + grid.Selected.Value;
    Exit;
  end;
  if ATag = -1 then
  begin
    if HitCard(gridAbout) and (gridAbout.Selected <> nil) then
      Result := gridAbout.Selected.Name + ' : ' + gridAbout.Selected.Value;
    Exit;
  end;
  if ATag = 0 then
  begin
    if HitCard(card1) then begin Result := CardRowOf(lbl1.Caption, val1.Caption, sub1.Caption); Exit; end;
    if HitCard(card2) then begin Result := CardRowOf(lbl2.Caption, val2.Caption, sub2.Caption); Exit; end;
    if HitCard(card3) then begin Result := CardRowOf(lbl3.Caption, val3.Caption, sub3.Caption); Exit; end;
    if HitCard(card4) then begin Result := CardRowOf(lbl4.Caption, val4.Caption, sub4.Caption); Exit; end;
    if HitCard(card5) then begin Result := CardRowOf(lbl5.Caption, val5.Caption, sub5.Caption); Exit; end;
    if HitCard(card6) then begin Result := CardRowOf(lbl6.Caption, val6.Caption, sub6.Caption); Exit; end;
    if HitCard(info) then begin Result := '采集状态 : ' + info.Title + ' · ' + info.Message; Exit; end;
    if HitCard(cardSum) then
    begin
      Result := lblSumTitle.Caption + #13#10
        + lblSumOs.Caption + #13#10 + lblSumBoard.Caption + #13#10
        + lblSumBios.Caption + #13#10 + lblSumNet.Caption;
      Exit;
    end;
  end;
  if ATag = 1 then
  begin
    if HitCard(cardL1) then begin Result := CardRowOf(lblL1.Caption, valL1.Caption, subL1.Caption); Exit; end;
    if HitCard(cardL2) then begin Result := CardRowOf(lblL2.Caption, valL2.Caption, subL2.Caption); Exit; end;
    if HitCard(cardL3) then begin Result := CardRowOf(lblL3.Caption, valL3.Caption, subL3.Caption); Exit; end;
    if HitCard(cardL4) then begin Result := CardRowOf(lblL4.Caption, valL4.Caption, subL4.Caption); Exit; end;
    if HitCard(cardChart) then
    begin
      Result := lblLiveTitle.Caption + ' : CPU ' + valL1.Caption + ' · 内存 ' + valL2.Caption
        + '（' + lblLiveSub.Caption + '）';
      Exit;
    end;
    if HitCard(infoLive) then
    begin
      Result := infoLive.Title + ' : ' + infoLive.Message;
      Exit;
    end;
  end;
end;

function TfrmMain.HitPageTag(const SP: TPoint): Integer;
var
  P: TPoint;
begin
  Result := -99;
  if pnlOverview.Visible then
  begin
    P := pnlOverview.ScreenToClient(SP);
    if PtInRect(pnlOverview.ClientRect, P) then begin Result := 0; Exit; end;
  end;
  if pnlLive.Visible then
  begin
    P := pnlLive.ScreenToClient(SP);
    if PtInRect(pnlLive.ClientRect, P) then begin Result := 1; Exit; end;
  end;
  if pnlAbout.Visible then
  begin
    P := pnlAbout.ScreenToClient(SP);
    if PtInRect(pnlAbout.ClientRect, P) then begin Result := -1; Exit; end;
  end;
  if pnlDetail.Visible then
  begin
    P := pnlDetail.ScreenToClient(SP);
    if PtInRect(pnlDetail.ClientRect, P) then
    begin
      Result := CurrentPageTag;
      if Result < 2 then Result := 2;
      Exit;
    end;
  end;
end;

procedure TfrmMain.CopyCurrentPage;
var
  Tag, N: Integer;
  Txt: string;
begin
  Tag := CurrentPageTag;
  Txt := BuildPageText(Tag);
  if Trim(Txt) = '' then
  begin
    SetInfo('没有可复制的内容', '当前页面暂无可复制的文本。', 2);
    Exit;
  end;
  try
    Clipboard.AsText := Txt;
    N := Length(Txt);
    SetInfo('本页已复制', Format('当前页面“%s”内容已复制到剪贴板（%d 字符）。', [PageNameOfTag(Tag), N]), 1);
    SetStatus('已复制当前页：' + PageNameOfTag(Tag));
  except
    on E: Exception do
      SetInfo('复制失败', E.Message, 3);
  end;
end;

procedure TfrmMain.btnCopyPageClick(Sender: TObject);
begin
  CopyCurrentPage;
end;

procedure TfrmMain.miCopyPageClick(Sender: TObject);
begin
  CopyCurrentPage;
end;

procedure TfrmMain.miCopyRowClick(Sender: TObject);
begin
  if Trim(FMenuRowText) = '' then Exit;
  try
    Clipboard.AsText := FMenuRowText;
    SetInfo('已复制当前行', '已复制到剪贴板：' + FirstLineOf(FMenuRowText), 1);
    SetStatus('已复制当前行到剪贴板');
  except
    on E: Exception do
      SetInfo('复制失败', E.Message, 3);
  end;
end;

procedure TfrmMain.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  SP: TPoint;
  Tag: Integer;
  InGrid: Boolean;
  G: TW11PropertyGrid;
  ListHwnd, PrevFocus: HWND;
begin
  { 属性表内部 TW11PropertyList 仅在拥有键盘焦点时才响应滚轮；
    页面上的滚轮由这里统一接管：临时聚焦内部列表并同步转发消息，随后还原焦点 }
  if Msg.message = WM_MOUSEWHEEL then
  begin
    GetCursorPos(SP);
    Tag := HitPageTag(SP);
    if Tag = -1 then
      G := gridAbout
    else if Tag >= 2 then
      G := grid
    else
      G := nil;
    if (G = nil) or (G.Handle = 0) then Exit;
    ListHwnd := FindWindowEx(G.Handle, 0, 'TW11PropertyList', nil);
    if ListHwnd = 0 then Exit;
    PrevFocus := Windows.GetFocus;
    if PrevFocus <> ListHwnd then
      Windows.SetFocus(ListHwnd);
    SendMessage(ListHwnd, WM_MOUSEWHEEL, Msg.wParam, Msg.lParam);
    if (PrevFocus <> 0) and (PrevFocus <> ListHwnd) and IsWindow(PrevFocus) then
      Windows.SetFocus(PrevFocus);
    Handled := True;
    Exit;
  end;

  if (Msg.message <> WM_RBUTTONDOWN) and (Msg.message <> WM_RBUTTONUP) then Exit;
  GetCursorPos(SP);
  Tag := HitPageTag(SP);
  if Tag = -99 then Exit;                    { 右侧控制面板等非页面区域不弹页面菜单 }

  if Msg.message = WM_RBUTTONDOWN then
  begin
    { 属性表内部用子窗口绘制列表，右键不会自动选行：
      注入一次真实左键输入，让属性表选中光标所在行，供“复制当前行”使用 }
    InGrid := False;
    if Tag >= 2 then
      InGrid := (Msg.hwnd = grid.Handle) or IsChild(grid.Handle, Msg.hwnd)
    else if Tag = -1 then
      InGrid := (Msg.hwnd = gridAbout.Handle) or IsChild(gridAbout.Handle, Msg.hwnd);
    if InGrid then
    begin
      mouse_event(MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0);
      mouse_event(MOUSEEVENTF_LEFTUP, 0, 0, 0, 0);
    end;
    Exit;
  end;

  { WM_RBUTTONUP：延迟约 70 ms 再弹菜单，等待上面注入的左键选中行生效 }
  FMenuPoint := SP;
  FMenuTimer.Enabled := True;
  Handled := True;
end;

{ ---------------------------- 响应式布局 ---------------------------- }

procedure TfrmMain.LayoutAll;
const
  M = 16;       { 主面板左右外边距 }
  G = 12;       { 卡片间距 }
  CARD_H = 112; { 概览页指标卡片高度 }
var
  W, H, CW, X2, InfoY, SumY, SumH, SW, SX: Integer;
  MiniH, MiniW, MiniY, InfoLY, HintY, ChartH, NoteH, X: Integer;
begin
  if not FLayoutReady then Exit;
  if csDestroying in ComponentState then Exit;

  { ---- 顶部栏：标题/副标题左对齐，实时状态右对齐 ---- }
  lblTitle.SetBounds(24, 8, 520, 28);
  lblSubTitle.SetBounds(24, 37, 640, 18);
  lblTopStat.SetBounds(ClientWidth - 24 - 320, 21, 320, 24);

  { ---- 右侧控制面板：卡片随窗口高度伸缩，底部说明文字填充剩余空间 ---- }
  cardSide.SetBounds(8, 8, pnlSide.ClientWidth - 16, pnlSide.ClientHeight - 16);
  W := cardSide.Width - 36;
  if W < 180 then W := 180;
  X := 18;
  lblSideTitle.SetBounds(X, 10, W, 26);
  lblSideSub.SetBounds(X, 34, W, 16);
  lblIntTitle.SetBounds(X, 54, W, 16);
  cbInterval.SetBounds(X, 70, W, 28);
  swAuto.SetBounds(X, 100, W, 26);
  btnRefresh.SetBounds(X, 130, W, 34);
  btnCopyPage.SetBounds(X, 168, W, 32);
  btnCopy.SetBounds(X, 204, W, 32);
  btnExport.SetBounds(X, 240, W, 32);
  lblAliasTitle.SetBounds(X, 280, W, 16);
  edAlias.SetBounds(X, 297, W, 26);
  lblTimeTitle.SetBounds(X, 329, W, 16);
  teDate.SetBounds(X, 347, 132, 44);
  teWeek.SetBounds(X + 132 + 8, 347, W - 132 - 8, 44);
  teTime.SetBounds(X, 395, 132, 44);
  lblStatTitle.SetBounds(X, 445, W, 16);
  lblStat1.SetBounds(X, 462, W, 20);
  lblStat2.SetBounds(X, 481, W, 18);
  lblStat3.SetBounds(X, 499, W, 18);
  NoteH := cardSide.Height - 521 - 10;
  if NoteH < 30 then NoteH := 30;
  lblSideNote.SetBounds(X, 521, W, NoteH);

  W := pnlMain.ClientWidth;
  H := pnlMain.ClientHeight;
  if (W < 200) or (H < 200) then Exit;

  { ---- 概览页：6 张指标卡按两列等宽排布，系统概览卡片填充剩余高度 ---- }
  CW := (W - M * 2 - G) div 2;
  X2 := M + CW + G;
  LayoutInfoCard(card1, lbl1, val1, sub1, pb1, M, 12, CW, CARD_H);
  LayoutInfoCard(card2, lbl2, val2, sub2, pb2, X2, 12, CW, CARD_H);
  LayoutInfoCard(card3, lbl3, val3, sub3, pb3, M, 12 + CARD_H + 10, CW, CARD_H);
  LayoutInfoCard(card4, lbl4, val4, sub4, pb4, X2, 12 + CARD_H + 10, CW, CARD_H);
  LayoutInfoCard(card5, lbl5, val5, sub5, pb5, M, 12 + (CARD_H + 10) * 2, CW, CARD_H);
  LayoutInfoCard(card6, lbl6, val6, sub6, pb6, X2, 12 + (CARD_H + 10) * 2, CW, CARD_H);

  InfoY := 12 + (CARD_H + 10) * 3;
  info.SetBounds(M, InfoY, W - M * 2, 46);
  SumY := InfoY + 46 + 10;
  SumH := H - SumY - 12;
  if SumH < 120 then SumH := 120;
  cardSum.SetBounds(M, SumY, W - M * 2, SumH);
  SW := cardSum.Width div 3;
  if SW < 150 then SW := 150;
  if SW > 260 then SW := 260;
  SX := cardSum.Width - 20 - SW;
  lblSumTitle.SetBounds(20, 10, SX - 32, 24);
  lblSparkTitle.SetBounds(SX, 14, SW, 16);
  spark.SetBounds(SX, 34, SW, SumH - 48);
  lblSumOs.SetBounds(20, 36, SX - 32, 20);
  lblSumBoard.SetBounds(20, 58, SX - 32, 20);
  lblSumBios.SetBounds(20, 80, SX - 32, 20);
  lblSumNet.SetBounds(20, 102, SX - 32, 20);

  { ---- 实时监控页：趋势图与 4 张指标小卡片按宽度等分，提示区贴底 ---- }
  HintY := H - 12 - 36;
  lblLiveHint.SetBounds(18, HintY, W - 36, 36);
  InfoLY := HintY - 10 - 46;
  infoLive.SetBounds(M, InfoLY, W - M * 2, 46);
  MiniH := 96;
  MiniY := InfoLY - 10 - MiniH;
  MiniW := (W - M * 2 - G * 3) div 4;
  LayoutMiniCard(cardL1, lblL1, valL1, subL1, M, MiniY, MiniW, MiniH);
  LayoutMiniCard(cardL2, lblL2, valL2, subL2, M + (MiniW + G), MiniY, MiniW, MiniH);
  LayoutMiniCard(cardL3, lblL3, valL3, subL3, M + (MiniW + G) * 2, MiniY, MiniW, MiniH);
  LayoutMiniCard(cardL4, lblL4, valL4, subL4, M + (MiniW + G) * 3, MiniY, MiniW, MiniH);
  ChartH := MiniY - 10 - 12;
  if ChartH < 220 then ChartH := 220;
  cardChart.SetBounds(M, 12, W - M * 2, ChartH);
  lblLiveTitle.SetBounds(20, 10, cardChart.Width - 40, 28);
  lblLiveSub.SetBounds(20, 40, cardChart.Width - 40, 18);
  chart.SetBounds(16, 66, cardChart.Width - 32, ChartH - 82);

  { ---- 详情页：卡片与属性表随主面板宽高伸缩 ---- }
  cardDetail.SetBounds(M, 12, W - M * 2, H - 24);
  lblDetTitle.SetBounds(20, 12, cardDetail.Width - 40, 28);
  lblDetSub.SetBounds(20, 42, cardDetail.Width - 40, 18);
  grid.SetBounds(16, 68, cardDetail.Width - 32, cardDetail.Height - 82);
  if grid.Width >= 900 then
    grid.NameWidth := 300
  else if grid.Width >= 700 then
    grid.NameWidth := 250
  else
    grid.NameWidth := 220;

  { ---- 关于页：标题 + 简介 + 信息属性表 ---- }
  cardAbout.SetBounds(M, 12, W - M * 2, H - 24);
  lblAbtTitle.SetBounds(20, 12, cardAbout.Width - 40, 28);
  lblAbtSub.SetBounds(20, 42, cardAbout.Width - 40, 18);
  lblAbtIntro.SetBounds(20, 68, cardAbout.Width - 40, 52);
  gridAbout.SetBounds(16, 128, cardAbout.Width - 32, cardAbout.Height - 144);
  if gridAbout.Width >= 900 then
    gridAbout.NameWidth := 240
  else if gridAbout.Width >= 700 then
    gridAbout.NameWidth := 210
  else
    gridAbout.NameWidth := 180;

  { ---- 状态栏：四个面板按窗口宽度等比分配 ---- }
  W := sb.ClientWidth;
  if (FSBStatus <> nil) and (W > 200) then
  begin
    FSBStatus.Width := (W * 31) div 100;
    FSBCollect.Width := (W * 21) div 100;
    FSBPerf.Width := (W * 25) div 100;
    FSBGpu.Width := W - FSBStatus.Width - FSBCollect.Width - FSBPerf.Width;
  end;
end;

{ ---------------------------- 通用显示 ---------------------------- }

procedure TfrmMain.SetInfo(const ATitle, AMsg: string; AKind: Integer);
begin
  info.Title := ATitle;
  info.Message := AMsg;
  case AKind of
    1: info.Severity := isSuccess;
    2: info.Severity := isWarning;
    3: info.Severity := isError;
  else
    info.Severity := isInformational;
  end;
end;

procedure TfrmMain.SetStatus(const S: string);
begin
  if FSBStatus <> nil then
    FSBStatus.Text := S;
end;

end.
