object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = '硬件信息查看器 · HardwareInfo'
  ClientHeight = 760
  ClientWidth = 1200
  Color = 16184563
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnShow = FormShow
  OnDestroy = FormDestroy
  OnResize = FormResize
  TextHeight = 17
  object pnlTop: TCnPanel
    Left = 0
    Top = 0
    Width = 1200
    Height = 64
    Align = alTop
    BevelOuter = bvNone
    Color = 16777215
    ParentBackground = False
    TabOrder = 0
    object lblTitle: TW11TextBlock
      Left = 24
      Top = 12
      Width = 520
      Height = 28
      Caption = '硬件信息查看器 · HardwareInfo'
      Foreground = tcPrimary
      TextStyle = txSubtitle
    end
    object lblSubTitle: TW11TextBlock
      Left = 24
      Top = 42
      Width = 620
      Height = 18
      Caption = '本机硬件档案与实时监控 · 离线采集 · 不加载驱动'
      Foreground = tcSecondary
      TextStyle = txCaption
    end
    object lblTopStat: TW11TextBlock
      Left = 720
      Top = 22
      Width = 456
      Height = 22
      Caption = '正在初始化…'
      Foreground = tcAccent
      TextStyle = txBodyStrong
    end
  end
  object sb: TW11StatusBar
    Left = 0
    Top = 732
    Width = 1200
    Height = 28
    Align = alBottom
    ShowSeparators = True
    ShowTopLine = True
    SimplePanel = False
    SimpleText = ''
  end
  object nav: TW11NavigationView
    Left = 0
    Top = 64
    Width = 196
    Height = 668
    Align = alLeft
    Caption = '导航'
    CompactPaneWidth = 56
    Expanded = True
    ItemIndex = 0
    OpenPaneWidth = 196
    ShowMenuButton = False
    TabOrder = 1
  end
  object pnlSide: TCnPanel
    Left = 920
    Top = 64
    Width = 280
    Height = 668
    Align = alRight
    BevelOuter = bvNone
    Color = 16184563
    ParentBackground = False
    TabOrder = 2
    object cardSide: TW11Card
      Left = 8
      Top = 8
      Width = 264
      Height = 652
      Radius = 10
      ShowBorder = True
      Surface = sfCard
      object lblSideTitle: TW11TextBlock
        Left = 18
        Top = 16
        Width = 220
        Height = 26
        Caption = '控制面板'
        Foreground = tcPrimary
        TextStyle = txSubtitle
      end
      object lblSideSub: TW11TextBlock
        Left = 18
        Top = 44
        Width = 228
        Height = 18
        Caption = '刷新、导出与设备标识'
        Foreground = tcSecondary
        TextStyle = txCaption
      end
      object lblIntTitle: TW11TextBlock
        Left = 18
        Top = 78
        Width = 220
        Height = 18
        Caption = '自动刷新间隔'
        Foreground = tcSecondary
        TextStyle = txCaption
      end
      object cbInterval: TW11ComboBox
        Left = 18
        Top = 100
        Width = 228
        Height = 32
        TabOrder = 0
      end
      object swAuto: TW11ToggleSwitch
        Left = 18
        Top = 138
        Width = 228
        Height = 30
        Caption = '自动刷新'
        TabOrder = 1
      end
      object btnRefresh: TCnButton
        Left = 18
        Top = 184
        Width = 228
        Height = 38
        Caption = '立即刷新'
        TabOrder = 2
      end
      object btnCopyPage: TW11Button
        Left = 18
        Top = 188
        Width = 228
        Height = 34
        Caption = '复制本页'
        TabOrder = 3
      end
      object btnCopy: TW11Button
        Left = 18
        Top = 230
        Width = 228
        Height = 36
        Caption = '复制完整报告'
        TabOrder = 4
      end
      object btnExport: TW11Button
        Left = 18
        Top = 272
        Width = 228
        Height = 36
        Caption = '导出报告文件'
        Kind = bkAccent
        TabOrder = 5
      end
      object lblAliasTitle: TW11TextBlock
        Left = 18
        Top = 324
        Width = 220
        Height = 18
        Caption = '设备别名（写入报告）'
        Foreground = tcSecondary
        TextStyle = txCaption
      end
      object edAlias: TInlineEdit
        Left = 18
        Top = 346
        Width = 228
        Height = 30
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clBlack
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 5
        TabStop = True
        Text = '我的工作站'
      end
      object lblTimeTitle: TW11TextBlock
        Left = 18
        Top = 392
        Width = 220
        Height = 18
        Caption = '当前日期 · 星期 · 时间'
        Foreground = tcSecondary
        TextStyle = txCaption
      end
      object teDate: TStDateEdit
        Left = 18
        Top = 414
        Width = 132
        Height = 44
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        TabOrder = 6
        TabStop = False
        ReadOnly = True
      end
      object teWeek: TStWeekEdit
        Left = 158
        Top = 414
        Width = 88
        Height = 44
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 7
        TabStop = False
        ReadOnly = True
      end
      object teTime: TStTimeEdit
        Left = 18
        Top = 462
        Width = 132
        Height = 44
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        TabOrder = 8
        TabStop = False
        ReadOnly = True
      end
      object lblStatTitle: TW11TextBlock
        Left = 18
        Top = 470
        Width = 220
        Height = 18
        Caption = '采集状态'
        Foreground = tcSecondary
        TextStyle = txCaption
      end
      object lblStat1: TW11TextBlock
        Left = 18
        Top = 490
        Width = 228
        Height = 18
        Caption = '等待采集'
        Foreground = tcPrimary
        TextStyle = txBodyStrong
      end
      object lblStat2: TW11TextBlock
        Left = 18
        Top = 511
        Width = 228
        Height = 18
        Caption = '—'
        Foreground = tcSecondary
        TextStyle = txCaption
      end
      object lblStat3: TW11TextBlock
        Left = 18
        Top = 530
        Width = 228
        Height = 18
        Caption = '—'
        Foreground = tcSecondary
        TextStyle = txCaption
      end
      object lblSideNote: TW11TextBlock
        Left = 18
        Top = 572
        Width = 228
        Height = 72
        Caption = 'WMI 静态档案 + 原生 API 实时采样；不加载内核驱动，不依赖 .NET 或第三方运行库。'
        Foreground = tcTertiary
        TextStyle = txCaption
        WordWrap = True
      end
    end
  end
  object pnlMain: TCnPanel
    Left = 196
    Top = 64
    Width = 724
    Height = 668
    Align = alClient
    BevelOuter = bvNone
    Color = 16184563
    ParentBackground = False
    TabOrder = 3
    object pnlOverview: TPanel
      Left = 0
      Top = 0
      Width = 724
      Height = 668
      Align = alClient
      BevelOuter = bvNone
      Color = 16184563
      ParentBackground = False
      TabOrder = 0
      object card1: TW11Card
        Left = 16
        Top = 16
        Width = 340
        Height = 130
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lbl1: TW11TextBlock
          Left = 18
          Top = 12
          Width = 290
          Height = 20
          Caption = 'CPU 使用率'
          Foreground = tcPrimary
          TextStyle = txBodyStrong
        end
        object val1: TW11TextBlock
          Left = 18
          Top = 24
          Width = 304
          Height = 34
          Caption = '--'
          Foreground = tcPrimary
          TextStyle = txTitle
        end
        object sub1: TW11TextBlock
          Left = 18
          Top = 62
          Width = 306
          Height = 16
          Caption = '正在读取处理器信息…'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object pb1: TW11ProgressBar
          Left = 18
          Top = 94
          Width = 304
          Height = 8
          Position = 0
        end
      end
      object card2: TW11Card
        Left = 372
        Top = 16
        Width = 340
        Height = 130
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lbl2: TW11TextBlock
          Left = 18
          Top = 12
          Width = 290
          Height = 20
          Caption = '内存'
          Foreground = tcPrimary
          TextStyle = txBodyStrong
        end
        object val2: TW11TextBlock
          Left = 18
          Top = 24
          Width = 304
          Height = 34
          Caption = '--'
          Foreground = tcPrimary
          TextStyle = txTitle
        end
        object sub2: TW11TextBlock
          Left = 18
          Top = 62
          Width = 306
          Height = 16
          Caption = '正在读取内存信息…'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object pb2: TW11ProgressBar
          Left = 18
          Top = 94
          Width = 304
          Height = 8
          Position = 0
        end
      end
      object card3: TW11Card
        Left = 16
        Top = 158
        Width = 340
        Height = 130
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lbl3: TW11TextBlock
          Left = 18
          Top = 12
          Width = 290
          Height = 20
          Caption = '显卡 GPU'
          Foreground = tcPrimary
          TextStyle = txBodyStrong
        end
        object val3: TW11TextBlock
          Left = 18
          Top = 24
          Width = 304
          Height = 34
          Caption = '--'
          Foreground = tcPrimary
          TextStyle = txTitle
        end
        object sub3: TW11TextBlock
          Left = 18
          Top = 62
          Width = 306
          Height = 16
          Caption = '正在读取显卡信息…'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object pb3: TW11ProgressBar
          Left = 18
          Top = 94
          Width = 304
          Height = 8
          Position = 0
        end
      end
      object card4: TW11Card
        Left = 372
        Top = 158
        Width = 340
        Height = 130
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lbl4: TW11TextBlock
          Left = 18
          Top = 12
          Width = 290
          Height = 20
          Caption = '存储设备'
          Foreground = tcPrimary
          TextStyle = txBodyStrong
        end
        object val4: TW11TextBlock
          Left = 18
          Top = 24
          Width = 304
          Height = 34
          Caption = '--'
          Foreground = tcPrimary
          TextStyle = txTitle
        end
        object sub4: TW11TextBlock
          Left = 18
          Top = 62
          Width = 306
          Height = 16
          Caption = '正在读取存储设备…'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object pb4: TW11ProgressBar
          Left = 18
          Top = 94
          Width = 304
          Height = 8
          Position = 0
        end
      end
      object card5: TW11Card
        Left = 16
        Top = 300
        Width = 340
        Height = 130
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lbl5: TW11TextBlock
          Left = 18
          Top = 12
          Width = 290
          Height = 20
          Caption = '网络吞吐'
          Foreground = tcPrimary
          TextStyle = txBodyStrong
        end
        object val5: TW11TextBlock
          Left = 18
          Top = 24
          Width = 304
          Height = 34
          Caption = '--'
          Foreground = tcPrimary
          TextStyle = txTitle
        end
        object sub5: TW11TextBlock
          Left = 18
          Top = 62
          Width = 306
          Height = 16
          Caption = '正在读取网络适配器…'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object pb5: TW11ProgressBar
          Left = 18
          Top = 94
          Width = 304
          Height = 8
          Position = 0
        end
      end
      object card6: TW11Card
        Left = 372
        Top = 300
        Width = 340
        Height = 130
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lbl6: TW11TextBlock
          Left = 18
          Top = 12
          Width = 290
          Height = 20
          Caption = '电池与温度'
          Foreground = tcPrimary
          TextStyle = txBodyStrong
        end
        object val6: TW11TextBlock
          Left = 18
          Top = 24
          Width = 304
          Height = 34
          Caption = '--'
          Foreground = tcPrimary
          TextStyle = txTitle
        end
        object sub6: TW11TextBlock
          Left = 18
          Top = 62
          Width = 306
          Height = 16
          Caption = '正在读取温度传感器…'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object pb6: TW11ProgressBar
          Left = 18
          Top = 94
          Width = 304
          Height = 8
          Position = 0
        end
      end
      object info: TW11InfoBar
        Left = 16
        Top = 446
        Width = 696
        Height = 46
        Closable = False
        Message = '后台线程正在通过 WMI 读取硬件档案，界面保持可操作…'
        Severity = isInformational
        Title = '正在采集硬件信息'
      end
      object cardSum: TW11Card
        Left = 16
        Top = 506
        Width = 696
        Height = 148
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblSumTitle: TW11TextBlock
          Left = 20
          Top = 14
          Width = 300
          Height = 24
          Caption = '系统概览'
          Foreground = tcPrimary
          TextStyle = txBodyStrong
        end
        object lblSumOs: TW11TextBlock
          Left = 20
          Top = 46
          Width = 452
          Height = 18
          Caption = '操作系统  正在读取…'
          Foreground = tcPrimary
          TextStyle = txBody
        end
        object lblSumBoard: TW11TextBlock
          Left = 20
          Top = 70
          Width = 452
          Height = 18
          Caption = '主    板  正在读取…'
          Foreground = tcPrimary
          TextStyle = txBody
        end
        object lblSumBios: TW11TextBlock
          Left = 20
          Top = 94
          Width = 452
          Height = 18
          Caption = '固    件  正在读取…'
          Foreground = tcPrimary
          TextStyle = txBody
        end
        object lblSumNet: TW11TextBlock
          Left = 20
          Top = 118
          Width = 452
          Height = 18
          Caption = '主 网 卡  正在读取…'
          Foreground = tcPrimary
          TextStyle = txBody
        end
        object lblSparkTitle: TW11TextBlock
          Left = 486
          Top = 28
          Width = 196
          Height = 16
          Caption = 'CPU 占用 · 最近 30 秒'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object spark: TW11Sparkline
          Left = 486
          Top = 54
          Width = 192
          Height = 52
        end
      end
    end
    object pnlLive: TPanel
      Left = 0
      Top = 0
      Width = 724
      Height = 668
      Align = alClient
      BevelOuter = bvNone
      Color = 16184563
      ParentBackground = False
      TabOrder = 1
      Visible = False
      object cardChart: TW11Card
        Left = 16
        Top = 16
        Width = 696
        Height = 376
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblLiveTitle: TW11TextBlock
          Left = 20
          Top = 14
          Width = 400
          Height = 28
          Caption = '实时趋势'
          Foreground = tcPrimary
          TextStyle = txSubtitle
        end
        object lblLiveSub: TW11TextBlock
          Left = 20
          Top = 46
          Width = 620
          Height = 18
          Caption = '最近 30 秒 · 横轴为距当前的秒数（0 = 现在）· 纵轴单位 %'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object chart: TW11Chart
          Left = 16
          Top = 74
          Width = 664
          Height = 288
          AutoScale = False
          Kind = ckLine
          Maximum = 100.000000000000000000
          Minimum = 0.000000000000000000
          ShowGrid = True
          ShowLegend = True
        end
      end
      object cardL1: TW11Card
        Left = 16
        Top = 404
        Width = 168
        Height = 116
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblL1: TW11TextBlock
          Left = 14
          Top = 12
          Width = 144
          Height = 18
          Caption = 'CPU 使用率'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object valL1: TW11TextBlock
          Left = 14
          Top = 28
          Width = 144
          Height = 32
          Caption = '—'
          Foreground = tcPrimary
          TextStyle = txSubtitle
        end
        object subL1: TW11TextBlock
          Left = 14
          Top = 76
          Width = 144
          Height = 16
          Caption = '每秒刷新'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
      end
      object cardL2: TW11Card
        Left = 192
        Top = 404
        Width = 168
        Height = 116
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblL2: TW11TextBlock
          Left = 14
          Top = 12
          Width = 144
          Height = 18
          Caption = '内存使用率'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object valL2: TW11TextBlock
          Left = 14
          Top = 28
          Width = 144
          Height = 32
          Caption = '—'
          Foreground = tcPrimary
          TextStyle = txSubtitle
        end
        object subL2: TW11TextBlock
          Left = 14
          Top = 76
          Width = 144
          Height = 16
          Caption = '—'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
      end
      object cardL3: TW11Card
        Left = 368
        Top = 404
        Width = 168
        Height = 116
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblL3: TW11TextBlock
          Left = 14
          Top = 12
          Width = 144
          Height = 18
          Caption = '磁盘读取'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object valL3: TW11TextBlock
          Left = 14
          Top = 28
          Width = 148
          Height = 32
          Caption = '—'
          Foreground = tcPrimary
          TextStyle = txSubtitle
        end
        object subL3: TW11TextBlock
          Left = 14
          Top = 76
          Width = 144
          Height = 16
          Caption = '写入 —'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
      end
      object cardL4: TW11Card
        Left = 544
        Top = 404
        Width = 168
        Height = 116
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblL4: TW11TextBlock
          Left = 14
          Top = 12
          Width = 144
          Height = 18
          Caption = '网络下行'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object valL4: TW11TextBlock
          Left = 14
          Top = 28
          Width = 148
          Height = 32
          Caption = '—'
          Foreground = tcPrimary
          TextStyle = txSubtitle
        end
        object subL4: TW11TextBlock
          Left = 14
          Top = 76
          Width = 144
          Height = 16
          Caption = '上行 —'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
      end
      object infoLive: TW11InfoBar
        Left = 16
        Top = 536
        Width = 696
        Height = 50
        Closable = False
        Message = 'CPU / 内存 / 网络 / 磁盘 / 频率由 Win32 API 直接读取；GPU 负载由后台线程查询性能计数器。'
        Severity = isInformational
        Title = '实时指标不经过 WMI'
      end
      object lblLiveHint: TW11TextBlock
        Left = 18
        Top = 596
        Width = 690
        Height = 40
        Caption = '温度类指标受固件与驱动限制：本程序不加载内核驱动，CPU / GPU 温度显示为“不可用”，磁盘温度在 WMI 可靠性计数器可用时自动显示。'
        Foreground = tcTertiary
        TextStyle = txCaption
        WordWrap = True
      end
    end
    object pnlDetail: TPanel
      Left = 0
      Top = 0
      Width = 724
      Height = 668
      Align = alClient
      BevelOuter = bvNone
      Color = 16184563
      ParentBackground = False
      TabOrder = 2
      Visible = False
      object cardDetail: TW11Card
        Left = 16
        Top = 16
        Width = 696
        Height = 636
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblDetTitle: TW11TextBlock
          Left = 20
          Top = 16
          Width = 648
          Height = 28
          Caption = '详细信息'
          Foreground = tcPrimary
          TextStyle = txSubtitle
        end
        object lblDetSub: TW11TextBlock
          Left = 20
          Top = 48
          Width = 648
          Height = 18
          Caption = '请选择左侧分类'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object grid: TW11PropertyGrid
          Left = 16
          Top = 78
          Width = 664
          Height = 540
          Radius = 0
          ShowBorder = False
          ShowDescription = False
          Surface = sfTransparent
          TabOrder = 0
        end
      end
    end
    object pnlAbout: TPanel
      Left = 0
      Top = 0
      Width = 724
      Height = 668
      Align = alClient
      BevelOuter = bvNone
      Color = 16184563
      ParentBackground = False
      TabOrder = 3
      Visible = False
      object cardAbout: TW11Card
        Left = 16
        Top = 16
        Width = 696
        Height = 636
        Radius = 10
        ShowBorder = True
        Surface = sfCard
        object lblAbtTitle: TW11TextBlock
          Left = 20
          Top = 16
          Width = 648
          Height = 28
          Caption = '关于本软件'
          Foreground = tcPrimary
          TextStyle = txSubtitle
        end
        object lblAbtSub: TW11TextBlock
          Left = 20
          Top = 46
          Width = 648
          Height = 18
          Caption = '硬件信息查看器 · HardwareInfo'
          Foreground = tcSecondary
          TextStyle = txCaption
        end
        object lblAbtIntro: TW11TextBlock
          Left = 20
          Top = 74
          Width = 648
          Height = 48
          Caption = '轻量级硬件信息查看器'
          Foreground = tcPrimary
          TextStyle = txBody
          WordWrap = True
        end
        object gridAbout: TW11PropertyGrid
          Left = 16
          Top = 136
          Width = 664
          Height = 480
          Radius = 0
          ShowBorder = False
          ShowDescription = False
          Surface = sfTransparent
          TabOrder = 0
        end
      end
    end
  end
  object timer: TTimer
    Interval = 1000
    OnTimer = TimerTimer
    Left = 16
    Top = 552
  end
end
