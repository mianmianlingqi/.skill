Option Strict Off
Imports System
Imports System.IO
Imports NXOpen

Module ExportJt
    Sub Main(ByVal args() As String)
        If args.Length < 4 Then
            Throw New Exception("参数不足：需要 <输入PRT> <输出JT> <JT配置文件> <结构类型>")
        End If

        Dim inputPrt As String = args(0)
        Dim outputJt As String = args(1)
        Dim configFile As String = args(2)
        Dim structureName As String = args(3).ToLowerInvariant()

        If Not File.Exists(inputPrt) Then
            Throw New Exception("找不到输入PRT：" & inputPrt)
        End If

        Dim outputDir As String = Path.GetDirectoryName(outputJt)
        If outputDir IsNot Nothing AndAlso outputDir.Length > 0 AndAlso Not Directory.Exists(outputDir) Then
            Directory.CreateDirectory(outputDir)
        End If

        Dim theSession As Session = Session.GetSession()
        Dim loadStatus As PartLoadStatus = Nothing
        Dim basePart As BasePart = theSession.Parts.OpenBaseDisplay(inputPrt, loadStatus)
        If loadStatus IsNot Nothing Then
            loadStatus.Dispose()
        End If

        Dim jtCreator As JtCreator = theSession.PvtransManager.CreateJtCreator()

        If File.Exists(configFile) Then
            jtCreator.ConfigFile = configFile
        End If

        jtCreator.OutputJtFile = outputJt
        jtCreator.JtWrite = JtCreator.FileWrite.All
        jtCreator.IncludePmi = JtCreator.PmiOption.None
        jtCreator.UseRefset = JtCreator.RefsetOption.Default
        jtCreator.PreciseGeom = False
        jtCreator.MergeSheets = True
        jtCreator.MergeSolids = True

        Select Case structureName
            Case "perpart", "assembly", "part-assembly"
                jtCreator.JtfileStructure = JtCreator.FileStructure.PerPart
            Case "monolithic", "single"
                jtCreator.JtfileStructure = JtCreator.FileStructure.Monolithic
            Case "mimic"
                jtCreator.JtfileStructure = JtCreator.FileStructure.Mimic
            Case "fullshatter"
                jtCreator.JtfileStructure = JtCreator.FileStructure.FullShatter
            Case Else
                Throw New Exception("不支持的JT结构类型：" & structureName)
        End Select

        jtCreator.Commit()
        jtCreator.Destroy()
        theSession.CleanUpFacetedFacesAndEdges()
        theSession.Parts.CloseAll(BasePart.CloseModified.CloseModified, Nothing)
    End Sub
End Module
