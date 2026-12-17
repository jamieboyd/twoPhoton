#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3				// Use modern global access method and strict wave access
#pragma DefaultTab={3,20,4}		// Set default tab width in Igor Pro 9 and later
#pragma version = 2.1  			// Last Modified: 2026/12/16 by Jamie Boyd.
#pragma IgorVersion = 7			// Not sure about this. Perhaps some Igor 9isms have slipped in

#include <SaveRestoreWindowCoords>
#include "twoP_examineRGBthread"
#include "GUIPControls"
#include "GUIPList"
#include "GUIPProtoFuncs"
#include "GUIPSubWinUtils"
#include "GUIPRGB"


// **************************************** twoP_examine ****************************************************
// ------------------ Part of twoPhoton - Scanning Laser Microscopy with Igor Pro and NI-DAQmx --------------
// ----------------------------------------------------------------------------------------------------------
// --------- Code for Examining Scans created by twoPhoton. Many features for Analysis and Display ----------
// **********************************************************************************************************

// bitwidth of images, used for histograms and look up tables
Static Constant kTwoPimageBits = 12

//constants for scanning mode
Constant kLiveMode = 0
Constant kTimeSeries = 1
Constant kSingleImage = 2
Constant kLineScan = 3
Constant kZSeries = 4
Constant kePhysOnly = 5
Constant kMultiAq = 6

// Tabs on examine tab control at startup
StrConstant kTwoPTabList = "export;stacks;fourD;ROI;"

// path to where we load ipf files for examine Tab, relative to Igor Pro User Files
StrConstant kTwoPexTabPathStr = "twoPhoton"

// width, in characters, of the WaveNote ListBox used for displaying the experiment note
// If your text is spilling past the end of the line, set kExpNoteCharWid smaller
Static Constant kExpNoteCharWid = 38


//******************************************************************************************************
// Put function to make the  panel in the macros menu.
// also functions to add and remove examine tabs
Menu "Macros"
	Submenu "twoP"
		"twoP Panel", /Q, twoP_ExamineMakePanel()
		Submenu "Examine"
			"Add a Tab to the Examine TabControl",/Q ,twoP_ExamineAddTab()
			"Remove a Tab from the Examine TabControl",/Q, twoP_ExamineRemoveTab()
		end
	end
End 


//******************************************************************************************************
// Graph Marquee functions to do useful things on the scan graph
Menu "GraphMarquee"
	Submenu "twoP Examine"
		"Set Dark Fluorescence Region",/Q, twoP_ROIsetDarkFluorescence()
		"Do ROI", /Q,twoP_ROIdoMarquee()
		"Draw Scale Bar",/Q, twoP_UtilDrawScaleBar()
		"Measure Object",/Q, twoP_UtilMeasureMarquee()
	end
end



//******************************************************************************************************
// ----------------------------- Making global variables and controls for Examine tab ------------------
//******************************************************************************************************


//******************************** twoP_ExamineMakeFolder *********************************************
// Makes globals for Examine tab functions of the Nidaq Controls panel
// Last Modified 2025/08/08 by Jamie Boyd
Function twoP_ExamineMakeFolder()
	if(!(DataFolderexists("root:Packages:twoP:examine")))
		if(!(DataFolderExists("root:packages:twoP")))
			if(!(DataFolderExists("root:packages")))
				NewDataFolder root:Packages
			endif
			NewDataFolder root:Packages:twoP
		endif
		NewDataFolder root:Packages:twoP:examine
	else
		return 0
	endif
	//String that stores the name of the current scan, and display it in a title box on the Examine Panel
	string/g root:Packages:twoP:examine:curScan = "no current scan"	
	// Variable for scan numbers, when scans are sequentially numbered
	variable/G root:packages:twoP:Examine:curScanNum
	variable/G root:Packages:twoP:examine:FrameTime 
	// Wave is used by the ListBox on the Examine Panel to display the experiment note of the currently selected scan.
	make/t/n=0 root:Packages:twoP:examine:NoteListWave
	// Wave for Histogram
	String/G root:packages:twoP:examine:HistGraphSelChans = "ch1,"
	make/o/n =(2^kTwoPimageBits) root:Packages:twoP:Examine:HistWaveCh1
	WAVE HistWaveCh1 = root:Packages:twoP:Examine:HistWaveCh1
	setscale/p x, 0, 1	, "", HistWaveCh1
	// Waves for sliders on the histogram
	make/o root:Packages:twoP:examine:ImRangeLeftxCh1 = {(0.05 * 2^kTwoPimageBits),(0.05 * 2^kTwoPimageBits)}
	make/o root:Packages:twoP:examine:ImRangeLeftyCh1 = {0.1,inf}
	make/o root:Packages:twoP:examine:ImRangeRightxCh1 = {(0.95 * 2^kTwoPimageBits) ,(0.95 * 2^kTwoPimageBits)}
	make/o root:Packages:twoP:examine:ImRangeRightyCh1 = {0.1,inf}
	// Values to control which channels to show in the ScanGraph
	string/G root:packages:twoP:examine:ScanGraphSelChans = "ch1,"
	variable/G root:packages:twoP:examine:ShowScanGraphAxes
	// Waves to show frames from 3D waves in the scanGraph
	make/w/u/o/n =(500,500) root:packages:twoP:examine:scanGraph_ch1
	make/w/u/o/n =(500,500) root:packages:twoP:examine:scanGraph_ch2
	// waves to handle RGB composite display
	make/b/u/o/n =(500, 500, 3) root:packages:twoP:examine:scanGraph_rgb // layer 0 is for red, layer 1 is for green, layer 2 is for blue
	make/o/WAVE/n=3  root:packages:twoP:examine:rgbSources	// wave references to scanGraph_chx waves or actual channel waves for averages or linescans
	make/o/w/u/n=6 root:packages:twoP:examine:rgbfirstLasts
	WAVE rgbfirstLasts = root:packages:twoP:examine:rgbfirstLasts
	rgbfirstLasts [0] = 0	// red first color
	rgbfirstLasts [1] = 4095 // red last color
	rgbfirstLasts [2] = 0	// green first color
	rgbfirstLasts [3] = 4095 // green last color
	rgbfirstLasts [4] = 0	// blue first color
	rgbfirstLasts [5] = 4095 // blue last color
	setdimlabel 0, 0, firstRed, rgbfirstLasts
	setdimlabel 0, 1, lastRed, rgbfirstLasts
	setdimlabel 0, 2, firstGreen, rgbfirstLasts
	setdimlabel 0, 3, lastGreen, rgbfirstLasts
	setdimlabel 0, 4, firstBlue, rgbfirstLasts
	setdimlabel 0, 5, lastBlue, rgbfirstLasts
	// variable to save thread id
	variable/G root:packages:twoP:examine:rgbThreadGroupID = 0
	// Values to control image appearance with look up table
	// NB: modified 2016/11/08 to use unsigined integers
	string/G root:Packages:twoP:examine:LUTChan = "ch1" // image channel we are working with, ch1 is a pretty good guess. Others made as needed
	variable/G root:Packages:twoP:examine:Ch1FirstLUTColor = 0
	variable/G root:Packages:twoP:examine:Ch1LastLUTColor = (2^kTwoPimageBits)-1
	variable/G root:Packages:twoP:examine:Ch1CTable = 1 // Grays
	string/G  root:Packages:twoP:examine:Ch1CTableStr ="Grays"
	variable/G root:Packages:twoP:examine:Ch1LUTInvert = 0 //  don't invert
	variable/G root:Packages:twoP:examine:Ch1BeforeMode = 1 // 0 means first color, 1 means selected color, 2 means transparent
	String/G root:Packages:twoP:examine:Ch1BeforeColors = "0,0,65535" // blue
	variable/G root:Packages:twoP:examine:Ch1AfterMode = 1 // 0 means first color, 1 means selected color, 2 means transparent
	String/G root:Packages:twoP:examine:Ch1AfterColors = "65535,0,0" // red
	variable/G root:packages:twoP:Examine:Ch1LUTAuto =0 // 0 means use given first and last values, 1 means auto LUT,ignoring 1st and last
	variable/G root:packages:twoP:Examine:Ch1LUTto96 =0	// 1 means to adjust first and last to 96% of data values, not 100% for "to Data"
	// variablesfor RGBcolor
	variable/G root:packages:twoP:Examine:RGB_hasRGB = 0
	String/G root:packages:twoP:Examine:RGB_RedChan = "BLACK"
	String/G root:packages:twoP:Examine:RGB_GreenChan= "BLACK"
	String/G root:packages:twoP:Examine:RGB_BlueChan= "BLACK"
	// variables used for making the movie run in the background
	variable/g root:Packages:twoP:examine:Numframes	// The number of Frames in the current movie
	variable/g root:Packages:twoP:examine:CurFramePos	// The position of the slider
	variable/g root:packages:twoP:examine:FrameSliderStart // start position when doing a projection
	// Variables for dynamic ROI
	variable/G root:packages:twoP:examine:doDROI = 0
	variable/G root:Packages:twoP:examine:DROIRad = 0 // This variable stores the radius for the dynamic ROI from the examine panel
	variable/G root:packages:twoP:examine:doDROIRatio = 0
	string/G root:packages:twoP:examine:DROISelChans
	string/G root:packages:twoP:examine:DROITopChan
	string/G root:packages:twoP:examine:DROIBottomChan
	make/o/t/n=1 root:Packages:twoP:examine:scanListWave
	// Variables for Nidaq Traces Graph ROI deltaF processing
	variable/g root:Packages:twoP:examine:startffordeltaf =0		//The range of points at in the ROI wave used for determining the  "F"  used for calculating "deltaF" is stored in these two variables
	variable/g root:Packages:twoP:examine:endffordeltaf =5
	variable/g root:Packages:twoP:examine:ffordeltaf		//This variable is used to set baseline fluorescence from the first x points of the wave
	make/o/t/n= 0 root:Packages:twoP:examine:ROIListWave
	make/o/n= 0 root:Packages:twoP:examine:ROIListSelWave
end


//******************************** twoP_ExamineMakePanel *********************************************
// Makes the main control panel. Also makes sure Global Variables and Folders exist, and calls Initializing of Acquire Stuff, if Acquire Procedure is present
// Last Modified 2025/08/11 by Jamie Boyd
Function twoP_ExamineMakePanel()
	
	// if panel is already present, just bring it to front and exit, assuming everything else is done
	DoWindow/F twoP_controls
	if(V_Flag == 1)
		return 1
	endif
	// If no global variables found, Make Global variables 
	if(!(dataFolderExists("root:Packages:twoP:examine")))
		// Make global examine variables
		twoP_ExamineMakeFolder()
	endif
	
	// make path to get new tabs for examine tab control
	PathInfo exTabPath
	if(V_Flag == 0)
		string exTabPathStr = SpecialDirPath("Igor Pro User Files", 0, 0, 0 ) + "User Procedures:" + kTwoPexTabPathStr
		NewPath/o/q/z exTabPath, exTabPathStr
		PathInfo exTabPath
		if(V_Flag == 0)
			NewPath/M="Locate the twoP procedures." exTabPath, exTabPathStr
		endif
	endif
	// Make folders for scans and ROIs
	if(!(dataFolderExists("root:twoP_Scans")))
		newDataFolder/o root:twoP_Scans
	endif
	if(!(dataFolderExists("root:twoP_ROIS")))
		newDataFolder/o root:twoP_ROIS
	endif
	// Make the panel
	NewPanel /K=1 /W=(2,50,346,760) as "Two-Photon Controls"
	DoWindow/C twoP_Controls
	ModifyPanel /W=twoP_Controls, fixedSize= 1
	// Test for the presence of the acquire function to draw controls.
	variable AqPresent =(exists("twoP_AcquireAddControls" ) == 6) 
	// Add AcquireExamine tabcontrol and, if acquire proc is loaded, add acquire tab and its controls
	TabControl AcquireExamineTab, win =twoP_Controls, pos={0,1},size={344,709}, proc=GUIPTabProc,labelBack=(61166,61166,61166)
	if(aqPresent)
		TabControl AcquireExamineTab, win =twoP_Controls, tabLabel(0)="Acquire", tabLabel(1) = "Examine", value = 0
		GUIPTabNewTabCtrl("twoP_Controls", "AcquireExamineTab", TabList = "Acquire;Examine;", UserFunc = "twoP_ExamineTabCtrlProc", CurTab = 0)
		twoP_ExamineAddControls(1)
		funcref GUIPprotoFunc AcquireInit = $"twoP_AcquireInit"
		AcquireInit()
		Execute/P/Q "GUIPTabClick(\"twoP_Controls\", \"AcquireExamineTab\", \"Acquire\")"
	else //just the examine tab
		TabControl AcquireExamineTab, tabLabel(0)="Examine", value = 0
		GUIPTabNewTabCtrl("twoP_Controls", "AcquireExamineTab", TabList = "Examine", UserFunc = "twoP_ExamineTabCtrlProc", CurTab = 0)
		twoP_ExamineAddControls(0)
	endif
	// save/apply window position
	SetWindow twoP_Controls hook(savePosHook)= twoP_UtilSaveWinPosHook, hookevents = 2
	WC_WindowCoordinatesRestore("twoP_Controls")
end


//********************************* twoP_ExamineAddControls*****************************************
// Adds controls for the Examine functions to the Nidaq Controls panel
// Last Modified 2025/08/01 by Jamie Boyd
Function twoP_ExamineAddControls(able)
	variable able		// controls start out hidden when acquire is present
	// Current scan info and WaveNote
	SetVariable ScanNumSetVar win = twoP_Controls,pos={4.00,27.00},size={49.00,18.00},proc=twoP_ScanNumSetVarProc
	SetVariable ScanNumSetVar win = twoP_Controls,title=" ",fSize=12
	SetVariable ScanNumSetVar win = twoP_Controls,value=root:packages:twoP:examine:curScanNum
	SetVariable ScanNumSetVar win = twoP_Controls, disable = able
	PopupMenu ScansPopMenu win = twoP_Controls,pos={56.00,26.00},size={60.00,20.00},bodyWidth=60,proc=twoP_ScanPopMenuProc
	PopupMenu ScansPopMenu win = twoP_Controls,title="Scan:"
	if(able)
		PopupMenu ScansPopMenu win = twoP_Controls,mode=0,value=#"twoP_ScanListScans(\"0,1,2,3,4,5,\")"
	else
		PopupMenu ScansPopMenu win = twoP_Controls,mode=0,value=#"twoP_ScanListScans(\"1,2,3,4,5,\")"
	endif
	PopupMenu ScansPopMenu win = twoP_Controls, disable = able
	TitleBox CurScanTitleBox win = twoP_Controls,pos={118.00,28.00},size={57.00,15.00},fSize=12
	TitleBox CurScanTitleBox win = twoP_Controls,frame=0,variable=root:packages:twoP:examine:curScan
 	TitleBox CurScanTitleBox win = twoP_Controls, disable = able
	TitleBox ChannnelsTitleBox win = twoP_Controls, variable = root:packages:twoP:examine:DroiDSIcheck //DSI checkbox for dynamic ROI
	TitleBox ChannnelsTitleBox win = twoP_Controls,pos={7,54},size={139,12},title="Channels", fSize=12,frame=0
	TitleBox ChannnelsTitleBox win = twoP_Controls,disable=able
	TitleBox DateTimeTitleBox win = twoP_Controls, pos={215,54},size={116,12},title="Date and Time", fSize=12,frame=0
	TitleBox DateTimeTitleBox win = twoP_Controls,disable=able
	ListBox WaveNoteListBox win = twoP_Controls, pos={3,74},size={337,66},proc=twoP_ScanEditNoteProc,font="Courier",fSize=12
	ListBox WaveNoteListBox win = twoP_Controls,listWave=root:Packages:twoP:examine:NoteListWave
	ListBox WaveNoteListBox win = twoP_Controls,disable=able
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Setvariable ScanNumSetVar;Popupmenu ScansPopMenu;Titlebox CurScanTitleBox;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "TitleBox DateTimeTitleBox;Titlebox ChannnelsTitleBox;Listbox WaveNoteListBox;")
	// Histogram
	Button HistButton win = twoP_Controls,pos={6.00,144.00},size={67.00,20.00},proc=twoP_HistButtonProc
	Button HistButton win = twoP_Controls,title="Histogram",fSize=12
	Button HistButton win = twoP_Controls, disable = able
	PopupMenu HistChansPopmenu win = twoP_Controls,pos={77.00,144.00},size={55.00,20.00},bodyWidth=55,proc=twoP_HistGraphChansPopMenuProc
	PopupMenu HistChansPopmenu win = twoP_Controls,title="Chan",fSize=12
	PopupMenu HistChansPopmenu win = twoP_Controls,mode=0,value=#"twoP_HistGraphListChans()"
	PopupMenu HistChansPopmenu win = twoP_Controls, disable = able
	TitleBox SelHistChansTitle win = twoP_Controls,pos={133.00,146.00},size={23.00,15.00},fSize=12,frame=0
	TitleBox SelHistChansTitle win = twoP_Controls,variable=root:packages:twoP:examine:HistGraphSelChans
	TitleBox SelHistChansTitle win = twoP_Controls, disable = able
	CheckBox HistFrameCheck win = twoP_Controls,pos={212.00,145.00},size={53.00,15.00},proc=twoP_HistTypeCheckProc
	CheckBox HistFrameCheck win = twoP_Controls,title="Frame",fSize=12,value=1,mode=1
	CheckBox HistFrameCheck win = twoP_Controls,disable =able
	CheckBox HistStackCheck win = twoP_Controls,pos={272.00,145.00},size={50.00,15.00},proc=twoP_HistTypeCheckProc
	CheckBox HistStackCheck win = twoP_Controls,title="Stack",fSize=12,value=0,mode=1
	CheckBox HistStackCheck win = twoP_Controls, disable = able
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Button HistButton;PopupMenu HistChansPopmenu;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "TitleBox SelHistChansTitle;CheckBox HistFrameCheck;CheckBox HistStackCheck;")
	// Image Appearance
	// Channel selector
	PopupMenu LUTchanMenu win = twoP_Controls,pos={7.00,169.00},size={43.00,19.00},proc=twoP_LUTchanPopMenuProc
	PopupMenu LUTchanMenu win = twoP_Controls,title="LUT",fSize=12
	PopupMenu LUTchanMenu win = twoP_Controls,mode=0,value=#"twoP_ImGraphListDisplayedChans()"
	PopupMenu LUTchanMenu win = twoP_Controls, disable=able
	TitleBox LUTchanTitle win = twoP_Controls,pos={53.00,169.00},size={22.00,19.00},fSize=14,frame=0
	TitleBox LUTchanTitle win = twoP_Controls,fStyle=0,variable=root:Packages:twoP:examine:LUTChan
	TitleBox LUTchanTitle win = twoP_Controls, disable =able
	// LUT popmenu and inverter
	PopupMenu LUTpopUp win = twoP_Controls,pos={105.00,169.00},size={167.00,20.00},bodyWidth=167,proc=twoP_LUTPopMenuProc
	PopupMenu LUTpopUp win = twoP_Controls,fSize=12,mode=1,value=#"\"*COLORTABLEPOPNONAMES*\""
	PopupMenu LUTpopUp win = twoP_Controls,disable=able
	CheckBox LUTInvertCheck win = twoP_Controls,pos={282.00,172.00},size={50.00,16.00},proc=twoP_LUTInvertCheckProc
	CheckBox LUTInvertCheck win = twoP_Controls,title="Invert",fSize=12
	CheckBox LUTInvertCheck win = twoP_Controls,variable=root:Packages:twoP:examine:Ch2LUTInvert
	CheckBox LUTInvertCheck win = twoP_Controls,disable=able
	// Auto LUT checkbox
	CheckBox LUTautoCheck win = twoP_Controls,pos={6.00,198.00},size={40.00,15.00},proc=twoP_LUTAutoCheckProc
	CheckBox LUTautoCheck win = twoP_Controls,title="auto",fSize=12
	CheckBox LUTautoCheck win = twoP_Controls,variable=root:packages:twoP:examine:ch2LUTauto
	CheckBox LUTautoCheck win = twoP_Controls,disable=able
	// LUT slider
	MinMaxSlider_make ("twoP_Controls", "CPLUTslider", 3, 222, 313, 1, ((2^kTwoPimageBits)-2), 7, 0, "twoP_LUTSliderAction", 3)
	CustomControl CPLUTslider win = twoP_Controls,frame=0, focusRing=0, disable=able
	// LUT first/last setvars
	SetVariable LUTFirstValueSetVar win = twoP_Controls,pos={55.00,197.00},size={86.00,18.00},proc=twoP_LUTValsSetVarProc
	SetVariable LUTFirstValueSetVar win = twoP_Controls,title="First",fSize=12,format="%d"
	SetVariable LUTFirstValueSetVar win = twoP_Controls,limits={1,((2^kTwoPimageBits)-2),1},value=root:Packages:twoP:examine:Ch2FirstLUTColor
	SetVariable LUTFirstValueSetVar win = twoP_Controls,disable=able
	SetVariable LUTLastValueSetVar win = twoP_Controls,pos={142.00,197.00},size={84.00,18.00},proc=twoP_LUTValsSetVarProc
	SetVariable LUTLastValueSetVar win = twoP_Controls,title="Last",fSize=12,format="%d"
	SetVariable LUTLastValueSetVar win = twoP_Controls,limits={1,((2^kTwoPimageBits)-2),1},value=root:Packages:twoP:examine:Ch2LastLUTColor
	SetVariable LUTLastValueSetVar win = twoP_Controls,disable=able
	// adjust first/last to data range
	Button LUTtoDataButton win = twoP_Controls,pos={229.00,194.00},size={50.00,23.00},proc=twoP_LUTtoDataProc
	Button LUTtoDataButton win = twoP_Controls,title="to Data",fSize=12
	Button LUTtoDataButton win = twoP_Controls,disable = able
	CheckBox LUT96check win = twoP_Controls,disable=able,pos={284.00,198.00},size={52.00,14.00},proc=twoP_LUT96CheckProc
	CheckBox LUT96check win = twoP_Controls,title="96%",fSize=12,value=0
	// Before First color adjustments
	TitleBox LUTBeforeFirstTitle win = twoP_Controls,pos={7.00,259.00},size={94.00,15.00}
	TitleBox LUTBeforeFirstTitle win = twoP_Controls,title="Before First Use ",fSize=12,frame=0
	TitleBox LUTBeforeFirstTitle win = twoP_Controls,disable=able
	CheckBox LUTBeforeUseFirstCheck win = twoP_Controls,pos={106.00,259.00},size={38.00,15.00},proc=twoP_LUTBeforeModeCheckProc
	CheckBox LUTBeforeUseFirstCheck win = twoP_Controls,title="First",fSize=10,value=1,mode=1
	CheckBox LUTBeforeUseFirstCheck win = twoP_Controls,disable=able
	CheckBox LUTBeforeUseColorCheck win = twoP_Controls,pos={156.00,259.00},size={15.00,15.00},proc=twoP_LUTBeforeModeCheckProc
	CheckBox LUTBeforeUseColorCheck win = twoP_Controls,title="",fSize=12,value=0,mode=1
	CheckBox LUTBeforeUseColorCheck win = twoP_Controls,disable=able
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls,pos={171.00,256.00},size={50.00,20.00},proc=twoP_LUTBeforeColorPopMenuProc
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls,fSize=12
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls,mode=122,popColor=(0,0,65535),value=#"\"*COLORPOP*\""
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls,disable=able
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls,pos={171.00,256.00},size={50.00,20.00},proc=twoP_LUTBeforeColorPopMenuProc
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls,fSize=12
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls,mode=122,popColor=(0,0,65535),value=#"\"*COLORPOP*\""
	PopupMenu LUTBeforeColorPopUp win = twoP_Controls, disable = able
	CheckBox LUTBeforeUseTransCheck win = twoP_Controls,pos={232.00,259.00},size={86.00,15.00},proc=twoP_LUTBeforeModeCheckProc
	CheckBox LUTBeforeUseTransCheck win = twoP_Controls,title="Transparent",fSize=12,value=0,mode=1
	CheckBox LUTBeforeUseTransCheck win = twoP_Controls, disable = able
	// After Last color adjustments
	TitleBox LUTAfterLastTitle win = twoP_Controls,pos={7.00,276.00},size={80.00,15.00}
	TitleBox LUTAfterLastTitle win = twoP_Controls,title="After Last Use",fSize=12,frame=0
	TitleBox LUTAfterLastTitle win = twoP_Controls, disable = able
	CheckBox LUTAfterUseLastCheck win = twoP_Controls,pos={106.00,276.00},size={37.00,15.00},proc=twoP_LUTAfterModeCheckProc
	CheckBox LUTAfterUseLastCheck win = twoP_Controls,title="Last",fSize=10,value=1,mode=1
	CheckBox LUTAfterUseLastCheck win = twoP_Controls, disable = able
	CheckBox LUTAfterUseColorCheck win = twoP_Controls,pos={156.00,276.00},size={20.00,15.00},proc=twoP_LUTAfterModeCheckProc
	CheckBox LUTAfterUseColorCheck win = twoP_Controls,title=" ",value=0,mode=1
	CheckBox LUTAfterUseColorCheck win = twoP_Controls, disable =able
	PopupMenu LUTAfterColorPopUp win = twoP_Controls,pos={171.00,273.00},size={50.00,20.00},proc=twoP_LUTAfterColorPopMenuProc
	PopupMenu LUTAfterColorPopUp win = twoP_Controls,fSize=12
	PopupMenu LUTAfterColorPopUp win = twoP_Controls,mode=1,popColor=(65535,0,0),value=#"\"*COLORPOP*\""
	PopupMenu LUTAfterColorPopUp win = twoP_Controls, disable= able
	CheckBox LUTAfterUseTransCheck win = twoP_Controls,pos={232.00,276.00},size={86.00,15.00},proc=twoP_LUTAfterModeCheckProc
	CheckBox LUTAfterUseTransCheck win = twoP_Controls,title="Transparent",fSize=12,value=0,mode=1
	CheckBox LUTAfterUseTransCheck win = twoP_Controls, disable = able
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Checkbox HistFrameCheck;Checkbox HistStackCheck;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Popupmenu LUTpopUp;Checkbox LUTInvertCheck;Popupmenu LUTchanMenu;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Setvariable LUTFirstValueSetVar;Setvariable LUTLastValueSetVar;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Button LUTtoDataButton;Checkbox LUT96check;CustomControl CPLUTslider")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Titlebox LUTBeforeFirstTitle;Checkbox LUTBeforeUseFirstCheck;Checkbox LUTBeforeUseColorCheck;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Popupmenu LUTBeforeColorPopUp;Titlebox LUTAfterLastTitle;Checkbox LUTBeforeUseTransCheck;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Checkbox LUTAfterUseLastCheck;Checkbox LUTAfterUseColorCheck;Popupmenu LUTAfterColorPopUp;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Checkbox LUTAfterUseTransCheck;Checkbox LUTautoCheck;TitleBox LUTchanTitle;")
	// Movie Controls
	Button MovieButton win = twoP_Controls, pos={5,293},size={52,20},proc=twoP_MovieProc,title="movie"
	Button MovieButton win = twoP_Controls, disable=able
	Slider FramePositionSlider win = twoP_Controls, pos={64,293},size={275,49},proc=twoP_MovieDisplayFrame
	Slider FramePositionSlider win = twoP_Controls,limits={0,10,1},variable= root:Packages:twoP:examine:CurFramePos,vert= 0
	Slider FramePositionSlider win = twoP_Controls, disable = able
	Button PrevFrame win = twoP_Controls, pos={5,318},size={23,18},proc=twoP_MovieNextPrevious,title="<-"
	Button PrevFrame win = twoP_Controls, disable=able
	Button NextFrame win = twoP_Controls, pos={31,318},size={23,18},proc=twoP_MovieNextPrevious,title="->"
	Button NextFrame win = twoP_Controls, disable=able
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Button MovieButton;Slider FramePositionSlider;Button PrevFrame;Button NextFrame;")
	// Dynamic ROI
	CheckBox DROICheck win = twoP_Controls,pos={14,346},size={19,35},title="", proc=twoP_DROICheckProc
	CheckBox DROICheck win = twoP_Controls,variable=root:Packages:twoP:examine:doDROI
	CheckBox DROICheck win = twoP_Controls, disable=able
	SetVariable DROIRadSetVar win = twoP_Controls, pos={30,342},size={214,19},title="Dynamic ROI  Radius(pixels)", fSize=12
	SetVariable DROIRadSetVar win = twoP_Controls, limits={0,inf,1},value= root:Packages:twoP:examine:DROIRad
	SetVariable DROIRadSetVar win = twoP_Controls, disable=able
	
	PopupMenu DROIChansPopmenu win = twoP_Controls,pos={11.00,365.00},size={55.00,20.00},bodyWidth=55,proc=twoP_DROIChansPopMenuProc
	PopupMenu DROIChansPopmenu win = twoP_Controls,title="Chan",fSize=12
	PopupMenu DROIChansPopmenu win = twoP_Controls,mode=0,value=#"twoP_DROIListChans()",frame=0
	PopupMenu DROIChansPopmenu win = twoP_Controls, disable=able

	TitleBox SelDROIChansTitle win = twoP_Controls,pos={67.00,368.00},size={53.00,15.00},frame=0, fSize=12
	TitleBox SelDROIChansTitle win = twoP_Controls,variable=root:packages:twoP:examine:DROISelChans
	TitleBox SelDROIChansTitle win = twoP_Controls,disable=able
	
	PopupMenu dROItopChanPopUp win = twoP_Controls,pos={173.00,365.00},size={45.00,20.00},bodyWidth=45,proc=twoP_dROIRatioPopMenuProc
	PopupMenu dROItopChanPopUp win = twoP_Controls,title="top",fSize=12
	PopupMenu dROItopChanPopUp win = twoP_Controls,mode=0,value=#"twoP_ScanListImChans()"
	PopupMenu dROItopChanPopUp win = twoP_Controls,disable=able
	
	TitleBox dROItopChanTitle win = twoP_Controls,pos={220.00,368.00},size={19.00,15.00},fSize=12,frame=0
	TitleBox dROItopChanTitle win = twoP_Controls,variable=root:packages:twoP:examine:DROItopChan
	TitleBox dROItopChanTitle win = twoP_Controls,disable=able
	
	TitleBox dROIbottomChanTitle win = twoP_Controls,pos={311.00,368.00},size={19.00,15.00},fSize=12,frame=0
	TitleBox dROIbottomChanTitle win = twoP_Controls,variable=root:Packages:twoP:examine:dROIBottomChan
	TitleBox dROIBottomChanTitle win = twoP_Controls,disable=able
	
	
	PopupMenu dROIbottomChanPopUp win = twoP_Controls,pos={263.00,365.00},size={45.00,20.00},bodyWidth=45,proc=twoP_dROIRatioPopMenuProc
	PopupMenu dROIbottomChanPopUp win = twoP_Controls,title="bot",fSize=12
	PopupMenu dROIbottomChanPopUp win = twoP_Controls,mode=0,value=#"twoP_ScanListImChans()"
	PopupMenu dROIbottomChanPopUp win = twoP_Controls,disable=able
	
	TitleBox ROIbottomChanTitle win = twoP_Controls,pos={312.00,368.00},size={19.00,15.00},fSize=12,frame=0
	TitleBox ROIbottomChanTitle win = twoP_Controls,variable=root:packages:twoP:examine:ROIbottomChan
	TitleBox ROIbottomChanTitle win = twoP_Controls,disable=able

	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Checkbox DROICheck;Setvariable DROIRadSetVar;PopupMenu DROIChansPopmenu;TitleBox SelDROIChansTitle;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "PopupMenu dROItopChanPopUp;TitleBox dROItopChanTitle;PopupMenu dROIbottomChanPopUp;TitleBox dROIbottomChanTitle;")
	// Show Other windows
	GroupBox ShowOthersGroupBox win = twoP_Controls,pos={3,664},size={337,40},title="Show Other Windows", frame=0
	GroupBox ShowOthersGroupBox win = twoP_Controls, disable=able
	Button ShowTracesButton,win = twoP_Controls, pos={14,679},size={57,20},proc=twoP_TracesGraphShowProc,title="Traces"
	Button ShowTracesButton,win = twoP_Controls, disable=able
	Button ShowMiscAnalysisButton win = twoP_Controls, pos={96,679},size={99,20},proc=MakeMiscPanel,title="Misc Analysis"
	Button ShowMiscAnalysisButton win = twoP_Controls, disable=able
	Button ShowScansButton win = twoP_Controls, pos={230,679},size={49,20},proc=twoP_ScanShowScan,title="Scans"
	Button ShowScansButton win = twoP_Controls, disable=able
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine","GroupBox ShowOthersGroupBox;Button ShowTracesButton;Button ShowMiscAnalysisButton;")
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine","Button ShowScansButton;")
	// Examine tabControl
	// Use String for list of tabs on the examine tab control, use it to start a tabcontrol database 
	string tabList = kTwoPTabList
	SVAR/Z gTabList = root:packages:TCD:twoP_Controls:ExamineTabControl:tabList
	if(SVAR_EXISTS(gTabList))
		tabList = gTabList
	endif
	variable CurTab =0
	NVAR/Z gCurTab = root:packages:TCD:twoP_Controls:ExamineTabControl:curTab
	if(NVAR_EXISTS(gCurTab))
		curTab = gCurTab
	endif
	TabControl ExamineTabCtrl win = twoP_Controls,pos={3,388},size={337,269}, fSize=12, value= 0, proc = GUIPTabProc, labelBack=(61166,61166,61166)
	TabControl ExamineTabCtrl win = twoP_Controls, disable = able
	GUIPTabNewTabCtrl("twoP_Controls", "ExamineTabCtrl", TabList = tabList, UserFunc = "twoP_ExamineTabCtrlProc", curTab = curTab)
	GUIPTabAddCtrls("twoP_Controls", "AcquireExamineTab", "Examine", "Tabcontrol ExamineTabCtrl;")
	// add selected tabs to examine tabcontrol
	variable iT, nTabs = itemsinList(tabList)
	string addTab
	//Make sure the tab's procedure file is loaded 
	for(iT =0; iT < nTabs; iT += 1)
		addTab = stringfromList(iT, tabList, ";")
		TabControl ExamineTabCtrl, win = twoP_Controls, tabLabel(iT)= addTab
		Execute/P/Q "INSERTINCLUDE \"twoPex_" + addTab + "\""
	endfor
	Execute/P/Q "COMPILEPROCEDURES "	
	// Call the added tabs' add tab method
	for(iT =0; iT < nTabs; iT += 1)
		addTab = stringfromList(iT, tabList)
		if((iT ==curTab) &&(able == 0))
			Execute/P/Q "twoPex" + addTab + "_add(0)"
		else
			Execute/P/Q "twoPex" + addTab + "_add(1)"
		endif
	endfor

end


//******************************** twoP_ExamineAddTab ********************************
// Adds a tab to the Examine tab control. Each tab  has its own procedure file
// Last Modified 2026/09/10 by Jamie Boyd
Function twoP_ExamineAddTab()
	// make sure panel is open
	if((cmpstr("twoP_Controls", WinList( "twoP_Controls", "", "WIN:64"))) != 0)
		twoP_ExamineMakePanel()
	endif
	//List of tabs/files already loaded
	string exTabList = GUIPTabGetTabList("twoP_Controls", "ExamineTabCtrl")
	// make list of procedures that have not been loaded yet
	string AllFileList =  GUIPListFiles("exTabPath", ".ipf", "twoPex_*",1, "") 
	variable iFile, nFiles = itemsinList(allFileList, ";")
	string procList = "", aproc
	for(iFile =0;iFile < nFiles;iFile+=1)
		aproc =removeending(((stringFromList(iFile, AllFileList, ";"))[7, INF]), ".ipf")
		if (WhichListItem(aProc, exTabList, ";") == -1)
			procList = AddListItem(aproc, procList , ";")
		endif
	endfor
	// if nothing left to load, say so and exit
	if(cmpstr(procList, "") == 0)
		doalert 0, "There are no available twoP Examine tab procedures to load."
		return -1
	endif
	//put up a dialog to choose a tab to add
	string AddTab
	Prompt addTab, "Tab to add:" , popup, procList
	doPrompt "Add a Tab to the\"Examine\" tab control", addTab
	if(V_Flag) //cancel was clicked on the dialog, so exit
		return -1
	endif
	/// make sure examine tab is in front
	if(cmpStr(GUIPTabGetCurrentTab("twoP_Controls", "AcquireExamineTab"), "Examine") != 0)
		GUIPTabClick("twoP_Controls", "AcquireExamineTab", "Examine")
	endif
	if(GUIPTabAddTab("twoP_Controls", "ExamineTabCtrl", addTab, 3) == 1) //This eventuality should not even be a possibility
		doAlert 0, "That tab has already been added to the tabcontrol."
		return 1
	endif
	//Make sure the tab's procedure file is loaded and execute the Add tab procedure
	Execute/P/Q "INSERTINCLUDE \"twoPex_" + addTab + "\""
	Execute/P/Q "COMPILEPROCEDURES "
	Execute/P/Q "twoPex" + addTab + "_add(0)"
	return 0
end


//***************************************** twoP_ExamineRemoveTab ****************************************************
// Removes a tab from the Examine tabcontrol of the Two-Photon control panel. Assumes each tab has a procedure "_remove"
// Last Modified 2026/09/10 by Jamie Boyd
Function twoP_ExamineRemoveTab()
	//if thePanel window does not exist, exit with error
	if((cmpstr("twoP_Controls", WinList( "twoP_Controls", "", "WIN:64"))) != 0)
		doAlert 0, "The Two-Photon Control Panel is not open."
		return 1
	endif
	//put  up a dialog to choose a tab to remove
	string exTabList =GUIPTabGetTabList("twoP_Controls", "ExamineTabCtrl")
	// if only 1 tab, exit with error
	if(itemsinlist(exTabList, ";") == 1)
		doalert 0, "You must have at least one tab on the tab control."
		return 0
	endif
	string removeTab
	Prompt removeTab, "Tab to remove:" , popup, exTabList
	doPrompt "Remove a tab from the Examine TabControl", removeTab
	if(V_Flag) //cancel was clicked on the dialog, so exit
		return 1
	endif
	// Try to remove the tab and its controls from the tabcontrol
	if(GUIPTabRemoveTab("twoP_Controls", "ExamineTabCtrl", removeTab, 3))
		return 1
	endif
	// Call the procedure's remove function , if it exists, to do extra things like kill globals
	if((Exists("twoPex" + removeTab + "_remove")) == 6) // then the procedure exists
		funcref GUIPprotoFunc RemoveFunc = $"twoPex" + removeTab + "_remove"
		removeFunc()
	endif
	//Add a deleteinclude of the tabs procedure file to the operations que
	Execute/P/Q "DELETEINCLUDE \"twoPex_" + removeTab + "\""
	Execute/P/Q "COMPILEPROCEDURES "
end


// ************************************ twoP_ExamineTabCtrlProc****************************************
// Runs whenever a tab on the examine tabControl is selected, or when a new scan is selected.
// It runs whatever update function is provided by the procedure for the current tab
// All the hiding and showing of controls is done by the tabControl utilities procedure
// Last Modified 2026/09/10 by Jamie Boyd
Function twoP_ExamineTabCtrlProc(tca): TabControl
	STRUCT WMTabControlAction &tca 

	if(tca.eventCode == 2)
		String tabList = GUIPTabGetTabList("twoP_Controls", "ExamineTabCtrl")
		string theTab = StringFromList(tca.tab, tabList)
		funcref GUIPprotofunc tabFunc = $"twoPex" + theTab + "_Update"
		tabFunc()
	endif
end



//******************************************************************************************************
// ----------------------------- code for selecting a new scan for Current Scan ------------------------
//******************************************************************************************************


//****************************************** twoP_ScanListScans ****************************************************
// Returns a list of scans in the twoP_Scans folder, sorted by scan mode. Pass a comma separated list of scan types
// Last Modified 2025/08/02 by Jamie Boyd - made better method to list scans in a text wave
Function/S twoP_ScanListScans(modeList)
	string modeList // comma separated list of modes to be returned
	
	variable aMode
	variable iFolder, nFolders,i
	string aFolder
	// to list scans, make a FREE wave bigger than we need, and a variable to count number of scans
	make/t/free/n= 10000 tempForScanList
	variable nScans =0
	
	string LiveModeList = "", TimeSeriesList="", SingleImageList="", zSeriesList ="", lineScanList="",ephysOnlyList=""
	for(iFolder = 0,  nFolders=CountObjects("root:twoP_Scans:", 4) ; iFolder < nFolders; iFolder += 1)
		aFolder = GetIndexedObjName("root:twoP_Scans:", 4, iFolder)
		SVAR/Z scanStr = $"root:twoP_Scans:" + aFolder + ":" + aFolder + "_info"
		if((SVAR_EXISTS(scanStr)) &&(WhichListItem(stringbyKey("Mode", scanStr, "=", "\r"), modeList, ",", 0,0) > -1))
			tempForScanList [nScans] = aFolder
			nScans +=1
			aMode = numberbyKey("Mode", scanStr, "=", "\r")
			switch(aMode)
				case kLiveMode:
					LiveModeList += aFolder + ";"
					break
				case kTimeSeries:
					TimeSeriesList += aFolder + ";"
					break
				case kSingleImage:
					SingleImageList +=  aFolder + ";"
					break
				case kzSeries:
					zSeriesList += aFolder + ";"
					break
				case kLineScan:
					lineScanList += aFolder + ";"
					break
				case kePhysOnly:
					ephysOnlyList += aFolder + ";"
					break
			endSwitch
		endif
	endfor

	string outPutList = ""
	if(WhichListItem("0", modeList, ",") > -1)
		outPutList += "\\M1(Live;" + LiveModeList + "\\M1(-;"
	endif
	if(WhichListItem("1", modeList, ",") > -1)
		outPutList += "\\M1(Time Series;" + TimeSeriesList + "\\M1(-;"
	endif
	if(whichListItem( "2", modeList, ",") > -1)
		outPutList += "\\M1(Averages;" + SingleImageList + "\\M1(-;"
	endif
	if(whichListItem( "4", modeList, ",") > -1)
		outPutList += "\\M1(Z Stacks;" + zSeriesList + "\\M1(-;"
	endif
	if(whichListItem( "3", modeList, ",") > -1)
		outPutList += "\\M1(Line Scans;" + lineScanList + "\\M1(-;"
	endif
	if(whichListItem( "5", modeList, ",") > -1)
		outPutList += "\\M1(ePhys Only;" + ephysOnlyList
	endif
	if(strlen(outPutList) < 2)
		return "\\M1(No Scans"
	else
		return outPutList
	endif
end	

//******************************************** twoP_ScanNumSetVarProc **************************************************
// Function for the ScanNum setvar.If your scans are sequentially numbered, you can advance through them one at a time.
// Last modified Mar 18 2012 by Jamie Boyd
Function twoP_ScanNumSetVarProc(sva) : SetVariableControl
	STRUCT WMSetVariableAction &sva

	switch( sva.eventCode )
		case 1: // mouse up
		case 2: // Enter key
		case 3: // Live update
			SVAR curScan = root:Packages:twoP:examine:CurScan
			NVAR scanNum = root:packages:twoP:Examine:curScanNum
			scanNum = sva.dval
			string scanNumStr, newScan
			sprintf scanNumStr, "_%03d", scanNum
			newScan = stringFromList(0, curScan, "_")  + scanNumStr
			if(!(DataFolderExists("root:twoP_Scans:" + newScan)))
				if(!(sva.eventMod & 2)) // shift-click to advance through missing scans
					printf "No such scan:\"%s\"\r", newScan
					scanNum = str2num(stringfromlist(1, curScan, "_"))
				endif
				return 0
			endif
			STRUCT WMPopupAction pa
			pa.popStr = newScan
			pa.eventcode =2
			twoP_ScanPopMenuProc(pa)
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End

//*********************************** twoP_ScanNameInc ************************************************************
// Checks to see if a string is autoincrement compatable and, optionally, increments it.
// Used when the autoincrement  wavenames checkbox is on.
//  Last modified 2026/08/06 by Jamie Boyd - can also decrement now
// Last modified 2025/07/25 by Jamie Boyd - use sscanf
Function/s twoP_ScanNameInc(NewWaveName, inc)
	string NewWaveName
	variable inc		// if 0, don't increment., just check for compatibility. if 1, increment, if -1 decrement
	
	// see if wavename ends in an underscore followed by a  number
	string base 
	variable number=0
	sscanf NewWaveName, "%[A-Za-z,0-9]_%u", base, number
	if((V_flag ==2) && (inc)) // if V_flag ==1, NewWaveName did not have a number, no need to increment
		number += inc
	endif
	sprintf NewWaveName "%s_%03d", base, number
	NVAR scanNum = root:Packages:twoP:Acquire:NewScanNum
	scanNum = number
	return NewWaveName
end

//*********************************** twoP_ScanPopMenuProc *************************************************************
// Function for the Scan popup menu. This allows you to select a scan to display as the current scan in the ScanGraph window.
// Once here, you can view it as a movie, save it to disk, etc
// Last Modified 2026/08/06 by Jamie Boyd
Function twoP_ScanPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa
	switch( pa.eventCode )
		case 2: // mouse up
			SVAR curScan = root:Packages:twoP:examine:CurScan
			curScan = pa.popStr
			SVAR/Z scanNote =$"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
			if(!(SVAR_Exists(scanNote)))
				print "root:twoP_Scans:" + curScan + ":" + curScan + "_info"
			endif
			// if numeric series, set scan num
			NVAR scanNum = root:packages:twoP:Examine:curScanNum
			scanNum = str2num(stringfromlist(1, pa.popStr, "_"))
			// Get some variables from scan note
			variable mode = NumberByKey("mode",ScanNote, "=", "\r")
			variable doephys = itemsInList(StringByKey("ePhysChanDesc",ScanNote, "=", "\r"), ",")
			if(mode != kePhysOnly)
				// set RGB wave sources
				WAVE/WAVE rgbSources = root:packages:twoP:examine:rgbSources
				SVAR redChan = root:packages:twoP:examine:RGB_RedChan
				SVAR greenChan = root:packages:twoP:examine:RGB_GreenChan
				SVAR blueChan = root:packages:twoP:examine:RGB_BlueChan
				string baseName
				if ((mode == kLineScan) || (mode == kSingleImage))
					baseName = "root:twoP_Scans:" + curScan + ":" + curScan + "_"
				elseif ((mode == kLiveMode) || (mode == ktimeSeries) || (mode == kZseries))
					baseName = "root:packages:twoP:examine:scanGraph_"
				endif
				rgbSources[0] = $baseName + redChan
				rgbSources[1] = $baseName + greenChan
				rgbSources[2] = $baseName + blueChan
				twoP_ScanUpdateScanGraph(curScan)
			endif
			variable nTraces = GUIPCountObjs("root:twoP_Scans:" + CurScan, 1, "*avg*", 0) + GUIPCountObjs("root:twoP_Scans:" + CurScan, 1, "*ratio*", 0)
			if((doephys ==0) && (nTraces ==0))
				DoWindow/K twoP_TracesGraph
			else
				twoP_TracesGraphNew(curScan)
			endif
			// adjust the movie controls and visibility and change display
			twoP_ScanAdjustExamineControls(curScan)
			break
	endswitch
	return 0
End

 
// ************************************ twoP_ScanUpdateScanGraph ****************************************************************
//  Updates the subwindows in scanGraph when a new scan is selected
// Last Modified 2026/08/03 by Jamie Boyd
Function twoP_ScanUpdateScanGraph(curScan)
	string curScan

	// get reference to scan info string
	SVAR/Z ScanInfo = $"root:twoP_Scans:" + CurScan + ":" + CurScan + "_info"
	if(!(SVAR_EXISTS(ScanInfo)))
		printf "The info string for the scan, \"%s\" was not found.\r", CurScan
		return 1
	endif
	// scan mode
	variable scanMode = NumberByKey("Mode", ScanInfo, "=", "\r")
	if (scanMode == kEPhysOnly)
		return 0
	endif
	// channels existing for this scan - limit selected to these channels, delete if neccesary
	string scanChans = StringByKey("imChanDesc", ScanInfo, "=", "\r")
	// which channels are selected?
	SVAR selChans = root:packages:twoP:examine:ScanGraphSelChans
	if(itemsInList(selChans, ",") ==0)
		selChans = scanChans
	endif
	// resize scanGraph waves for timeSeries and Zseries, plus RGB wave
	twoP_ImGraphRGBstop() // cause we might resize some waves used by the thread
	string chansPlusRGB
	if ((scanMode == kTimeSeries) || (scanMode == kZSeries))
		chansPlusRGB = AddListItem("RGB", scanChans, ",")
	else
		chansPlusRGB = "RGB"
	endif
	string aChan
	variable iChan, nChans = itemsInList(chansPlusRGB, ",")
	variable xSize= NumberByKey("PixWidth", ScanInfo, "=", "\r")
	variable ySize = NumberByKey("PixHeight", ScanInfo, "=", "\r")
	variable xPixSize = NumberByKey("XpixSize", ScanInfo, "=", "\r")
	variable yPixSize =  NumberByKey("YpixSize", ScanInfo, "=", "\r")
	variable Xoffset = NumberByKey("Xoffset", ScanInfo, "=", "\r")
	variable Yoffset = NumberByKey("Yoffset", ScanInfo, "=", "\r")
	for (iChan =0; iChan < nChans; iChan +=1)
		aChan = stringFromList(iChan, chansPlusRGB, ",")
		WAVE/Z channelWave = $"root:packages:twoP:examine:scanGraph_" + aChan
		if (!(waveExists (channelWave)))
			if (cmpStr (aChan, "RGB") ==0)
				make/n=((xSize),(ySize), 3) channelWave
			else
				make/n=((xSize),(ySize)) channelWave
			endif
		else
			if (!((DimSize(channelWave, 0) == xSize) && (DimSize(channelWave, 1) == ySize)))
				if (cmpStr (aChan, "RGB") ==0)
					redimension/n=((xSize),(ySize), 3) channelWave
				else
					redimension/n=((xSize),(ySize)) channelWave
				endif
			endif
		endif
		SetScale/P X, xOffset, xPixSize, "m", channelWave
		if(scanMode == kLineScan)
			SetScale/P Y Yoffset, yPixSize, "s", channelWave
		else
			SetScale/P Y yOffset, yPixSize, "m", channelWave
		endif
	endfor
	twoP_ImGraphRGBstart()
	NVAR RGB_hasRGB = root:packages:twoP:examine:RGB_hasRGB
	if (RGB_hasRGB)
		NVAR gThreadGroupID = root:packages:twoP:examine:rgbThreadGroupID
		newdatafolder/o :tdata
		variable/G :tdata:toDoG = 7
		ThreadGroupPutDF gThreadGroupID, :tdata
	endif
	// remove what don't belong
	// make sure selected chans are in scan chans
	nChans = itemsInList(selChans, ",")
	for(iChan =nChans -1; iChan >= 0; iChan -=1)
		aChan = stringFromList(iChan, selChans, ",")
		if(WhichListItem(aChan, scanChans, ",", 0, 0) ==-1)
			selChans = RemoveFromList(aChan, selChans, ",")
		endif
	endfor
	// if scangraph exists, bring window to front and change title
	DoWindow/F twoPscanGraph
	if(V_Flag)		// scanGraph alreay exists
		DoWindow/T twoPscanGraph "twoP Scan:" + curScan	// re-title for current scan
		// handle resize mode properly for line scans
		STRUCT GUIPSubWin_WinInfoStruct info
		StructGet/S info, GetUserData ("twoPscanGraph", "", "subwinUtil")
		variable holdAspect = info.holdAspect
		variable reSizeByWidth = info.reSizeByWidth
		if (holdAspect)		// previous scan was not a line scan
			if (scanMode == kLineScan) // but this scan is
				GUIPSubWin_setResizeMode("twoPscanGraph", 1)
			endif
		else					// previous scan was a line scan
			if (scanMode != kLineScan) // but this scan isn't
				GUIPSubWin_setResizeMode("twoPscanGraph", 2 + reSizeByWidth)
			endif
		endif
		// remove subwindows that are not selected
		string existingSubWins =  RemoveFromList("controlPanel;GRGB", childwindowList("twoPscanGraph"), ";", 0)
		nChans = ItemsInList(existingSubWins, ";")
		for(iChan =0; iChan < nChans; iChan +=1)
			aChan = stringFromList(iChan, existingSubWins)
			if(WhichListItem(aChan [1,strlen(aChan)], selChans, ",") == -1)
				GUIPSubWin_Remove("twoPscanGraph", aChan)
			endif
		endfor
		// add or replace subwindows
		STRUCT GUIPSubWin_ContentStruct cs
		nChans = itemsInList(selChans, ",")
		for(iChan =0; iChan < nChans; iChan +=1)
			aChan = stringFromList(iChan, selChans, ",")
			twoP_ImGraphFillcs(cs, curScan, aChan)
			GUIPSubWin_Add(cs)
		endfor
		GUIPSubWin_FullScale("twoPscanGraph")
		GUIPSubWin_ReapportionSubWins("twoPscanGraph")
	else // new window from scratch
		twoP_ImGraphNew(CurScan)
	endif
end


//*********************************** twoP_ScanAdjustExamineControls ********************************************************
// Adjusts the Date and time info and the slider control on the examine scans panel to reflect the time of the current scan.
// It also disables the movie controls if the current scan is not a stack.
// Last modified 2025/09/19 by Jamie Boyd 
Function twoP_ScanAdjustExamineControls(curScan)
	string curScan

	SVAR/z ScanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	if(!(SVAR_EXISTS(ScanStr)))
		return 1
	endif
	NVAR FrameTime = root:Packages:twoP:examine:FrameTime
	NVAR NumFrames =root:Packages:twoP:examine:Numframes
	variable mode = numberbykey("mode", ScanStr, "=", "\r")
	// change the title box to reflect the current scan
	TitleBox CurScanTitleBox win = twoP_Controls, title= stringbykey("Scan Type", ScanStr, "=", "\r") + ":" + curScan
	// Change the info displayed about the current scan
	twoP_ScanShowNote("root:twoP_Scans:" + curScan + ":" + curScan + "_info")
	TitleBox DateTimeTitleBox Win=twoP_Controls, title =  secs2date(numberbykey("ExpTime", ScanStr, "=", "\r"),0) + " " + secs2Time(numberbykey("ExpTime",ScanStr, "=", "\r"),1)
	string ChanTitleStr = ""
	string scanChans = StringByKey("ImChanDesc", scanStr, "=", "\r")
	variable iChan, nChans = ItemsInList(scanChans, ",")
	if(nChans > 0)
		ChanTitleStr += "Img:"
		for(iChan =0; iChan < nChans; iChan +=1)
			ChanTitleStr += stringFromList(iChan, scanChans, ",") + ", "
		endfor
	endif
	string ePhysChans = StringByKey("ePhysChanDesc", scanStr, "=", "\r")
	nChans = ItemsInList(ePhysChans, ",")
	if(nChans > 0)
		ChanTitleStr += " ePhys:"
		for(iChan =0; iChan < nChans; iChan +=1)
			ChanTitleStr += stringFromList(iChan, ePhysChans, ",") + ", "
		endfor
	endif
	TitleBox ChannnelsTitleBox Win=twoP_Controls, title = ChanTitleStr
	// Make sure LUT chan points to a displayed channel
	if (mode != kepHysOnly)
		SVAR ScanGraphSelChans = root:packages:twoP:examine:ScanGraphSelChans
		STRUCT WMPopupAction pa
		pa.eventCode =2
		pa.popStr = stringFromList(0, ScanGraphSelChans, ",")
		twoP_LUTchanPopMenuProc(pa)
	endif
	// adjust movie and average controls
	variable movieAbleState
	if((mode == kTimeSeries) ||(mode == kZSeries))
		movieAbleState = 0
		// reset the slider values
		NVAR CurFramePos = root:Packages:twoP:examine:CurFramePos
		CurFramePos = 0
		FrameTime =  numberbykey("FrameTime", ScanStr, "=", "\r")
		NumFrames = numberbykey("NumFrames", ScanStr, "=", "\r")
		Slider FramePositionSlider, Win =twoP_Controls,limits={0,NumFrames-1,1}, value =0
	else	// not a stack, so hide
		movieAbleState = 1
		// turn off dynamic ROI before we hide its checkbox
		STRUCT WMCheckBoxAction cba
		cba.checked = 0
		cba.eventCode = 2
		twoP_DROICheckProc(cba)
	endif
	GUIPTabSetAbleState("twoP_Controls", "AcquireExamineTab", "Examine", "FramePositionSlider;MovieButton;PrevFrame;NextFrame;DROICheck", MovieAbleState, 1)
	// Adjust examineTabControl stuff for front tab
	controlinfo/w=twoP_controls ExamineTabCtrl
	STRUCT WMTabControlAction tca
	tca.ctrlName = "ExamineTabCtrl"
	tca.win = "twoP_Controls"
	tca.eventCode = 2
	tca.tab = V_Value
	twoP_ExamineTabCtrlProc(tca)
end


//****************************************************** twoP_ScanShowNote ************************************************
// Takes the wavenote of the current scan and puts it into the notelist wave, so it will fit nicely in the scrolling textbox
// on the examine scans panel. The character width is set by the constant kExpNoteCharWid. The best value can vary dependinig on your
// Igor version and operating system. So change kExpNoteCharWid as necessary. Inelegant, but it's the best you get right now
// Last Modified: 2016/11/24 by Jamie Boyd
function twoP_ScanShowNote(ScanStrName)
	string ScanStrName
	
	SVAR scanStr = $ScanStrName
	WAVE/T notelistwave = root:Packages:twoP:examine:notelistwave
	string theNoteStr = stringbykey("expnote", scanStr, "=", "\r")
	variable notelen = strlen(theNoteStr)
	variable ii, ie, ni
	Redimension/N=0 NoteListWave
	FOR(ii =0, ni =0, ie = kExpNoteCharWid; ii < noteLen; ii = ie +1, ie += kExpNoteCharWid + 1, ni += 1)
		if((ie < notelen) &&(cmpstr(theNoteStr [ii + kExpNoteCharWid], " ") != 0))
			do
				ie -= 1
				if(((cmpstr(theNoteStr [ie], " ")) == 0) ||(cmpstr(theNoteStr [ie], ";") == 0))
					break
				endif
			while(ie > ii)
			if((ie - ii) < 4)
				ie = ii + kExpNoteCharWid
			endif
		endif
		insertpoints ni, 1, NoteListWave
		NoteListWave [ni] = theNoteStr [ii, ie]
	ENDFOR
end

//************************************ twoP_ScanEditNoteProc *************************************************
// Allows you to edit the scan note by double clicking on the wave note textbox in the examine scans list box.
// Last Modified: 2026/09/09 by Jamie Boyd
Function twoP_ScanEditNoteProc(lba) : ListBoxControl
	STRUCT WMListboxAction &lba
	
	switch( lba.eventCode )
		case 3:  // double click
			SVAR CurScan = root:Packages:twoP:examine:curScan
			if(cmpStr(CurScan, "LiveScan") == 0)
				doAlert 0, "You can't edit a note for Live Scanning - it won't be saved anywhere."
				return 1
			endif
			SVAR scanStr = $"root:twoP_Scans:" + CurScan + ":" + curScan +"_info"
			string ExpNoteStr  = stringbykey("ExpNote",scanStr, "=", "\r")
			Prompt ExpNoteStr, "Experiment Note For " + CurScan + ":"
			DoPrompt "Edit the Experiment Note", ExpNoteStr
			if(V_Flag)
				return 1
			else
				// check for "=" and "\r" with char2num, replace with ":" and ";" respectively
				variable badChar =0, iChar, nChars = strlen(ExpNoteStr)
				For(iChar = 0; iChar < nChars; iChar +=1)
					if (char2num(ExpNoteStr [iChar]) == 61)
						ExpNoteStr [iChar, iChar]= ":"
						badChar=(1 | badChar)
					elseif(char2num(ExpNoteStr [iChar]) == 13)
						ExpNoteStr [iChar, iChar]= ";"
						badChar=(2 | badChar)
					endif
				endfor
				scanStr = ReplaceStringByKey("ExpNote", scanStr, ExpNoteStr, "=", "\r")
				twoP_ScanShowNote("root:twoP_Scans:" + CurScan + ":" + curScan +"_info")
				string alertStr
				if((badChar & 3) ==3)
					AlertStr = "Equals signs are used to separate keys and values and returns are used to separate key=value pairs "
				elseif(badChar & 1)
					AlertStr = "Equals signs are used to separate keys and values "
				elseif(badChar & 2)
					AlertStr = "Returns are used to separate key=value pairs "
				endif
				if(badChar)
					doAlert 0, AlertStr + "in the key=value map in the scan info string,and are unavailable for use in your experiment notes. key:value;key:value can be used, though."  
				endif
			endif
			break
	endswitch
	return 0            // other return values reserved
End


//******************************* twoP_ScanShowScan *************************************************************
// Scans button procedure. Shows the ScanGraph, or makes it
// Last Modified: 2026/09/11 by Jamie Boyd
Function twoP_ScanShowScan(ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			doWindow/F twoPscanGraph
			if(V_Flag ==0)
				SVAR curScan = root:packages:twoP:examine:curScan
				SVAR scanInfo = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
				if(numberbyKey("mode", scanInfo, ":", "\r") != kEphysOnly)
					twoP_ImGraphNew(curScan)
				endif
			endif
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End


//*********************************** twoP_ScanListImChans **********************************************
// Lists Image channels in a scan, as strings from imChanDesc. For use in popMenus to select a single channel
// Last Modified: 2025/07/23 by Jamie Boyd
function/S twoP_ScanListImChans()
	string chanlist
	SVAR curScan = root:packages:twoP:examine:curScan
	if(cmpStr(CurScan, "no current scan") ==0)
		// DoAlert 0, "There is no scan selected from which to choose a channel!"
		chanlist = ""
	else
		SVAR/Z scanNote = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
		if(!(SVAR_Exists(scanNote)))
			//DoAlert 0, "Can't find scan note for current scan!"
			chanlist = ""
		else
			chanlist = replaceString(",", stringbykey("imChanDesc", scanNote, "=", "\r"), ";")
		endif
	endif
	return chanlist
end


//***************************************** twoP_ScanListEphysChans ********************************************
// Lists ePhys channels in a scan, as strings from imChanDesc. For use in popMenus to select a single channel
// Last Modified: 2025/08/04 by Jamie Boyd
function/S twoP_ScanListEphysChans()
	string chanlist
	SVAR curScan = root:packages:twoP:examine:curScan
	if(cmpStr(CurScan, "no current scan") ==0)
		DoAlert 0, "There is no scan selected from which to choose a channel!"
		chanlist = ""
	else
		SVAR/Z scanNote = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
		if(!(SVAR_Exists(scanNote)))
			DoAlert 0, "Can't find scan note for current scan!"
			chanlist = ""
		else
			chanlist = replaceString(",", stringbykey("ePhysChanDesc", scanNote, "=", "\r"), ";")
		endif
	endif
	return chanlist
end



//******************************************************************************************************
// -----------------------------code for making and altering image scan graph--------------------------
//******************************************************************************************************



// ******************************* twoP_ImGraphFillcs ******************************************
// fills the structure used for plotting a scan channel in a subwindow on scanGraph
// Last Modified: 2026/09/11 by Jamie Boyd
// Struct for plotting an image channel
// Wave 0 the image, or for a 3D stack a wave made to hold a single image frame
// variable 0 is for scan Mode
// variable 1 is for show axes check
// variable 2-7  variables are for Live ROI
// variable 2 has Live roi
// variables 3-6: Left, top, right, bottom coordinates of live ROI
// variable 7 = 1 if aqcuire tab showing, 0 for examine
// string 0 is name of current scan
// string 1 is channel name
// string 2 is label for channel subwin
// strings 3+ is for names of ROIs
Function twoP_ImGraphFillcs(cs, curScan, aChan)
	STRUCT GUIPSubWin_ContentStruct &cs	//subwin plotting struct
	String curScan
	String aChan
	cs.nUserWaves=1
	cs.UserStrings [1] = aChan
	cs.subWin = "G" + aChan
	// info from scan info
	SVAR ScanInfo = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	variable mode = NumberByKey("mode",ScanInfo, "=", "\r")
	variable xSize = NumberByKey("PixWidth", ScanInfo, "=", "\r")
	variable ySize = NumberByKey("PixHeight", ScanInfo, "=", "\r")
	variable xPixSize =  NumberByKey("xPixSize", ScanInfo, "=", "\r")
	variable yPixSize =  NumberByKey("yPixSize", ScanInfo, "=", "\r")
	variable xOffset =  NumberByKey("Xoffset", ScanInfo, "=", "\r")
	variable yOffset =  NumberByKey("Yoffset", ScanInfo, "=", "\r")
	variable zSize =  NumberByKey("NumFrames", ScanInfo, "=", "\r")
	variable zOffset =  NumberByKey("ZPos", ScanInfo, "=", "\r")
	variable frameTime =  NumberByKey("FrameTime", ScanInfo, "=", "\r")
	// some things are done differently when acquiring a new scan
	Controlinfo /w = twoP_Controls AcquireExamineTab
	variable isAcquire =(cmpstr(S_Value, "Acquire") == 0) // 1 if called from acquiring tab, 0 if examining.
	// fill out non-variant parts of cs
	cs.graphName = "twoPscanGraph"
	funcref GUIPSubWin_AddProto cs.addContent = twoP_ImGraphSubWin
	cs.nUserVariables =7
	// other strings are used for names of any ROIs
	// current scan
	cs.UserStrings [0] = CurScan
	// scan Mode
	cs.userVariables [0] = mode
	// Show Axes?
	NVAR showAxes = root:packages:twoP:examine:ShowScanGraphAxes
	cs.userVariables [1] = showAxes
	// show Live ROI?
	if(((mode == kTimeSeries) ||(mode== kLiveMode)) &&(isAcquire==1))
		NVAR LiveROI = root:packages:twoP:acquire:liveROIcheck
		if (liveROI)
			cs.userVariables [2] = 1
			NVAR LroiL = root:packages:twoP:acquire:lROIL
			NVAR LroiT = root:packages:twoP:acquire:lROIT
			NVAR LroiR = root:packages:twoP:acquire:lROIR
			NVAR LroiB = root:packages:twoP:acquire:lROIB
			cs.userVariables [3] = LroiL
			cs.userVariables [4] = LroiT
			cs.userVariables [5] = LroiR
			cs.userVariables [6] = LroiB
		else
			cs.userVariables [2] = 0
		endif
	endif
	// examine or acquire
	cs.userVariables [7] = isAcquire // 1 if acquiring new image, else 0
	// show ROIs?
	string roiStr = GUIPListObjs("root:twoP_Scans:" + CurScan, 1, "*avg*",0, "") + GUIPListObjs("root:twoP_Scans:" + CurScan, 1, "*ratio*",0, "")
	variable iROI, numROIs = itemsinList(roiStr, ";")
	cs.nUserStrings = 3 + numROIs
	for(iROI =0; iROI < numROIs; iROI += 1)
		WAVE anAvg = $"root:twoP_Scans:" + curScan + ":" + stringFromList(iROI, roiStr, ";")
		cs.UserStrings [iROI + 3] = StringByKey("ROI", note(anAvg), "=", ";")
	endfor
	// add channel info
	sprintf cs.UserStrings[2], "%s", aChan
	if ((cmpStr(aChan, "RGB") == 0) || ((mode == kTImeSeries) || (mode == kZseries)))
		WAVE channelWave = $"root:packages:twoP:examine:scanGraph_" + aChan
	else
		WAVE channelWave = $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
	endif
	// special treatment for Time series or Zseries when not acquire
	if (!((isAcquire) || (cmpStr (aChan, "RGB") == 0)))
		Wave scanWave = $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
		if (mode == kTimeSeries)
			// make a kalman averge of first 20 frames
			KalmanSpecFrames(ScanWave, 0, min(19, zSize-1), channelWave, 0, 16)
			sprintf cs.UserStrings[2], "%s:%.2W0Ps to %.2W0Ps", aChan, 0, frameTime*max(19, zSize-1)
		elseif (mode == kZseries)
			// make a z-projection of the whole stack
			ProjectSpecFrames(ScanWave, 0, zSize-1, channelWave, 0, 2, 1)
			sprintf cs.UserStrings[2], "%s%.2W0Pm to %.2W0Pm", aChan, zOffset, zOffset + zSize * numberbyKey("ZstepSize",  ScanInfo, "=", "\r")
		endif
	endif
	WAVE cs.userWaves[0] = channelWave
end

// ****************************** twoP_ImGraphSubWin *******************************************
// Does the graphing for an image channel in a frehly created subwindow
// Last Modified 2025/08/04 by Jamie Boyd
Function twoP_ImGraphSubWin(cs)
	STRUCT GUIPSubWin_ContentStruct &cs
	// append the image
	appendimage cs.userWaves [0]
	ModifyGraph margin=1, fSize=12, axThick=1, tick=2,mirror = 0, standoff = 0,tlOffset(bottom)=-25, tlOffset(left)=-30
	ModifyGraph axRGB(left)=(65535,65535,65535),tlblRGB(left)=(65535,65535,65535),alblRGB(left)=(65535,65535,65535)
	ModifyGraph axRGB(bottom)=(65535,65535,65535),tlblRGB(bottom)=(65535,65535,65535),alblRGB(bottom)=(65535,65535,65535)
	Label  left "\\U"
	Label bottom "\\U"
	// if lineScan, flip right axis
	if(cs.userVariables[0] == kLineScan)
		Setaxis/A/R left
	endif
	//show axes?
	if(cs.userVariables [1] == 1)
		ModifyGraph nticks=5,noLabel=0
	else
		ModifyGraph nticks=0,noLabel=2
	endif
	// Show live ROI position?
	SetDrawLayer/K ProgFront
	if(cs.userVariables [2] == 1)
		SetDrawEnv xcoord= bottom,ycoord= left,fillpat= 0,linefgc=(0,0,0),linethick= 3.00
		DrawRect cs.UserVariables [3], cs.UserVariables [4], cs.UserVariables [5], cs.UserVariables [6]
		SetDrawEnv xcoord= bottom,ycoord= left,fillpat= 0,linefgc=(65535,65535,65535),linethick= 1, dash = 2
		DrawRect cs.UserVariables [3], cs.UserVariables [4], cs.UserVariables [5], cs.UserVariables [6]
		SetDrawLayer UserFront
	endif
	// add ROIs, if they exist
	variable red, green, blue
	string ROIbase
	variable iw
	for(iw =3; iw < cs.nUserStrings; iw += 1)
		ROIbase = cs.UserStrings [iW]
		WAVE/Z xWave = $"root:twoP_ROIS:" + RoiBase + "_x"
		WAVE/Z yWave = $"root:twoP_ROIS:" +RoiBase + "_y"
		if((waveExists(xWave)) &&(waveExists(yWave)))
			red= NumberByKey("Red", note(xWave), ":", ";")
			green= NumberByKey("Green", note(xWave), ":", ";")
			blue =  NumberByKey("Blue", note(xWave), ":", ";")
			appendToGraph /C=(red,green,blue) yWave vs xWave 
		endif
	endfor
	// text box
	string textStr= cs.userStrings[2]
	TextBox/W = $"twoPscanGraph#" +cs.subWin/C/N=PosText/F=0/A=LT/X=0.00/Y=0.00 textStr
	//apply LUT to image
	twoP_LUTApplysettings(cs.UserStrings [1])
end


// ******************************* twoP_ImGraphNew ****************************************
// Makes the scangraph of the current scan, starting from scratch
// Don't call it if scanGraph alreay exists
// Last Modified 2026/12/06 by Jamie Boyd
Function twoP_ImGraphNew(curScan)
	string curScan
	// If ScanGraph is open, bring it to the front and exit. 
	DoWindow/F twoPscanGraph
	if(V_Flag)
		return 1
	endif
	// some things are done differently when acquiring a new scan
	Controlinfo /w = twoP_Controls AcquireExamineTab
	variable isAcquire =(cmpstr(S_Value, "Acquire") == 0) // 1 if called from acquiring tab, 0 if examining.
	// get reference to scan info string
	SVAR/Z ScanStr = $"root:twoP_Scans:" + CurScan + ":" + CurScan + "_info"
	if(!(SVAR_EXISTS(scanStr)))
		doAlert 0, "The info string for the scan, \"" + CurScan + "\" was not found."
		return 1
	endif
	// Get scan mode
	variable mode = NumberByKey("mode",ScanStr, "=", "\r")
	// which channels exist for this scan?
	string imChanList = stringbykey("imChanDesc", scanStr, "=", "\r")
	// which channels are selected for display
	SVAR selScanChans = root:packages:twoP:examine:ScanGraphSelChans
	// limit selScanChans to imchans
	variable iChan, nChans = itemsInList(selScanChans, ",")
	string aChan
	for(iChan =nChans-1; iChan >= 0; iChan -=1)
		aChan = stringfromList(iChan, selScanChans, ",")
		if(WhichListItem(aChan, imChanList, ",") == -1)
			selScanChans = removeFromList(aChan, selScanChans, ",")
			nChans -=1
		endif
	endfor
	// info on wave size and dimension
	variable xSize = NumberByKey("PixWidth", ScanStr, "=", "\r") 
	variable ySize = NumberByKey("PixHeight", ScanStr, "=", "\r")
	variable xPixSize =  NumberByKey("xPixSize", ScanStr, "=", "\r")
	variable yPixSize =  NumberByKey("yPixSize", ScanStr, "=", "\r")
	variable xOffset =  NumberByKey("xOffset", ScanStr, "=", "\r")
	variable yOffset =  NumberByKey("yOffset", ScanStr, "=", "\r")
	// subwin plot structures
	STRUCT GUIPSubWin_UtilStruct us
	us.graphName = "twoPscanGraph"
	us.graphTitle = "twoP Scan:" +  curScan
	if(mode == kLineScan)
		us.holdAspect =0
		
		us.yEnd = yOffset - yPixSize/2
		us.yStart = us.yStart +(ySize * yPixSize)
	else
		us.holdAspect =1
		us.yStart = yOffset - yPixSize/2
		us.yEnd = us.yStart +(ySize * yPixSize)
	endif
	us.prefMoreCols = kSUBWIN_ADD_COLUMN
	us.killbehavior = 1
	us.nSubWins = nChans
	us.nCols = nChans
	us.nRows = 1
	us.reSizeByWidth = kSUBWIN_RESIZE_BY_HEIGHT
	us.xStart = xOffset - xPixSize/2
	us.xEnd = us.xStart +(xSize * xPixSize)
	// subwin plotting struct
	STRUCT GUIPSubWin_ContentStruct cs
	// add channel info
	for(iChan =0; iChan < nChans ; iChan +=1)
		aChan = stringfromList(iChan, selScanChans, ",")
		twoP_ImGraphFillcs(us.contentStructs [iChan], curScan, aChan)
	endfor
	GUIPSubWin_Display(us)
	// resize default control panel
	MoveSubWindow /W=twoPscanGraph#controlPanel fnum=(0, 90, 505, 0 )
	// Move subwin built-in controls
	GroupBox SubWinGroup win=twoPscanGraph#controlPanel,pos={362.00,30.00},size={143.00,63.00}
	PopupMenu arrangePopup win=twoPscanGraph#controlPanel,pos={365.00,32.00},size={157.00,19.00}
	PopupMenu SetResizePopMenu win=twoPscanGraph#controlPanel,pos={366.00,50.00},size={111.00,19.00},bodyWidth=76
	Button fullScaleButton win=twoPscanGraph#controlPanel, pos={418.00,70.00},size={60.00,20.00}
	// show axes
	CheckBox showAxesCheck win=twoPscanGraph#controlPanel,pos={371.00,72.00},size={41.00,15.00},proc=twoP_ImGraphShowAxesProc
	CheckBox showAxesCheck win=twoPscanGraph#controlPanel,title="Axes",variable= root:packages:twoP:examine:ShowScanGraphAxes
	// select channel
	GroupBox chanGroup win=twoPscanGraph#controlPanel,pos={1.00,1.00},size={505.00,32.00}
	PopupMenu ScanChansPopmenu win=twoPscanGraph#controlPanel,pos={4.00,8.00},size={60.00,19.00},bodyWidth=60,proc=twoP_ImGraphChansProc
	PopupMenu ScanChansPopmenu win=twoPscanGraph#controlPanel,title="Display",fSize=12
	PopupMenu ScanChansPopmenu win=twoPscanGraph#controlPanel,mode=0,value=#"twoP_ImGraphListChans()"
	TitleBox SelChansTitle win=twoPscanGraph#controlPanel,pos={68.00,10.00},size={22.00,15.00},fSize=12,frame=0
	TitleBox SelChansTitle win=twoPscanGraph#controlPanel,variable=root:Packages:twoP:examine:ScanGraphSelChans
	// RGB
	CheckBox RGBcheck win=twoPscanGraph#controlPanel,pos={146.00,9.00},size={38.00,15.00},proc=twoP_ImGraphRGBCheckProc
	CheckBox RGBcheck win=twoPscanGraph#controlPanel,title="RGB",value=0, fSize=12, variable =root:packages:twoP:examine:RGB_hasRGB
	PopupMenu RedPopMenu win=twoPscanGraph#controlPanel,pos={193.00,7.00},size={32.00,19.00},bodyWidth=32,proc=twoP_ImGraphRGBPopMenuProc
	PopupMenu RedPopMenu win=twoPscanGraph#controlPanel,title="R",fSize=12,fColor=(65535,0,0)
	PopupMenu RedPopMenu win=twoPscanGraph#controlPanel,mode=0,value=#"twoP_ScanListImChans()+\";BLACK\""
	TitleBox RedChanTitle win=twoPscanGraph#controlPanel,pos={227.00,9.00},size={21.00,15.00},frame=0,fSize=12
	TitleBox RedChanTitle win=twoPscanGraph#controlPanel,variable=root:Packages:twoP:examine:RGB_RedChan
	PopupMenu GreenPopMenu win=twoPscanGraph#controlPanel,pos={283.00,7.00},size={32.00,19.00},bodyWidth=32,proc=twoP_ImGraphRGBPopMenuProc
	PopupMenu GreenPopMenu win=twoPscanGraph#controlPanel,title="G",fSize=12
	PopupMenu GreenPopMenu win=twoPscanGraph#controlPanel,mode=0,value=#"twoP_ScanListImChans()+\";BLACK\""
	TitleBox GreenChanTitle win=twoPscanGraph#controlPanel,pos={316.00,9.00},size={36.00,15.00},frame=0,fSize=12
	TitleBox GreenChanTitle win=twoPscanGraph#controlPanel,variable=root:Packages:twoP:examine:RGB_GreenChan
	PopupMenu BluePopmenu win=twoPscanGraph#controlPanel,pos={384.00,7.00},size={32.00,19.00},bodyWidth=32,proc=twoP_ImGraphRGBPopMenuProc
	PopupMenu BluePopmenu win=twoPscanGraph#controlPanel,title="B",fSize=12
	PopupMenu BluePopmenu win=twoPscanGraph#controlPanel,mode=0,value=#"twoP_ScanListImChans()+\";BLACK\""
	TitleBox BlueChanTitle win=twoPscanGraph#controlPanel,pos={418.00,9.00},size={27.00,15.00},frame=0,fSize=12
	TitleBox BlueChanTitle win=twoPscanGraph#controlPanel,variable=root:Packages:twoP:examine:RGB_BlueChan
	// LUT
	GroupBox LUTGroup win=twoPscanGraph#controlPanel,pos={0.00,30.00},size={364.00,63.00}
	PopupMenu LUTchanMenu win=twoPscanGraph#controlPanel,pos={4.00,34.00},size={52.00, 20.00},bodyWidth=52, proc=twoP_LUTchanPopMenuProc
	PopupMenu LUTchanMenu win=twoPscanGraph#controlPanel,title="LUT",fSize=12
	PopupMenu LUTchanMenu win=twoPscanGraph#controlPanel,mode=0,value=#"twoP_ImGraphListDisplayedChans()"
	TitleBox LUTchanTitle win=twoPscanGraph#controlPanel,pos={63.00,34.00},size={23.00,19.00},fSize=14,frame=0
	TitleBox LUTchanTitle win=twoPscanGraph#controlPanel,fStyle=1,variable=root:Packages:twoP:examine:LUTChan
	// first last
	SetVariable LUTFirstValueSetVar win=twoPscanGraph#controlPanel,pos={100.00,35.00},size={86.00,18.00},proc=twoP_LUTValsSetVarProc
	SetVariable LUTFirstValueSetVar win=twoPscanGraph#controlPanel,title="First",fSize=12,format="%d"
	SetVariable LUTFirstValueSetVar win=twoPscanGraph#controlPanel,limits={1,((2^kTwoPimageBits)-1),1},value=root:Packages:twoP:examine:Ch1FirstLUTColor
	SetVariable LUTLastValueSetVar win=twoPscanGraph#controlPanel,pos={187.00,35.00},size={84.00,18.00},proc=twoP_LUTValsSetVarProc
	SetVariable LUTLastValueSetVar win=twoPscanGraph#controlPanel,title="Last",fSize=12,format="%d"
	SetVariable LUTLastValueSetVar win=twoPscanGraph#controlPanel,limits={1,((2^kTwoPimageBits)-1),1},value=root:Packages:twoP:examine:Ch1LastLUTColor
	Button LUTtoDataButton win=twoPscanGraph#controlPanel,pos={272.00,32.00},size={50.00,23.00},proc=twoP_LUTtoDataProc
	Button LUTtoDataButton win=twoPscanGraph#controlPanel,title="to Data",fSize=12
	CheckBox LUT96check win=twoPscanGraph#controlPanel,pos={324.00,36.00},size={38.00,15.00},proc=twoP_LUT96CheckProc
	CheckBox LUT96check win=twoPscanGraph#controlPanel,title="96%",fSize=12
	CheckBox LUT96check win=twoPscanGraph#controlPanel,variable=root:Packages:twoP:examine:Ch1LUTto96
	//LUT slider
	MinMaxSlider_make ("twoPscanGraph#controlPanel", "SGLUTslider", 3, 59, 336, 1, ((2^kTwoPimageBits)-2), 7, 0, "twoP_LUTSliderAction", 3)
	CustomControl SGLUTslider win=twoPscanGraph#controlPanel,frame=0,focusRing=0
	// Set window hook function
	SetWindow twoPscanGraph hook(infoHook)= twoP_ImGraphHookProc, hookevents = 3
	WC_WindowCoordinatesRestore(us.graphName)
end


//******************************************************************************************************
// ----------------------------- Code for controls on the image scan graph control panel ------------------
//******************************************************************************************************

// ********************************* twoP_ImGraphListChans ****************************************
// Lists channels for display, with displayed channels checked
// Last Modified 2025/080/04 by Jamie Boyd
function/S twoP_ImGraphListChans()
	SVAR curScan = root:packages:twoP:examine:curScan
	SVAR scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	string chanList = StringByKey("imChanDesc", scanStr, "=", "\r")
	SVAR selChans = root:packages:twoP:examine:ScanGraphSelChans
	variable iChan, nChans = itemsInList(chanList, ",")
	string aChan, outList = ""
	for(iChan =0; iChan < nChans; iChan += 1)
		aChan = stringfromlist(iChan, chanList, ",")
			if(FindListItem(aChan, selChans, ",") > -1)
				outList += "\\M1!"  +num2char(18)
			endif
			outList += aChan + ";"
	endfor
	return outList
end

// ************************ twoP_ImGraphChansProc *************************************************
// adds or removes a subwindow for a channel from the image scan graph
// Last Modified 2025/08/04 by Jamie Boyd
Function twoP_ImGraphChansProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR selChans = root:packages:twoP:examine:ScanGraphSelChans
			if(FindListItem(pa.popStr, selChans, ",") > -1)
				selChans = sortList(removeFromList(pa.popStr, selChans, ","), ",")
				string thegraph = stringfromlist(0, pa.win, "#")
				GUIPSubWin_Remove(thegraph, "G" + pa.popStr)
			else
				selChans = sortList(addlistItem(pa.popStr, selChans, ","), ",")
				// add graph
				SVAR curScan = root:packages:twoP:examine:CurScan
				STRUCT GUIPSubWin_ContentStruct cs
				twoP_ImGraphFillcs(cs, curScan, pa.popStr)
				GUIPSubWin_Add(cs)
			endif
			break
		case -1: // control being killed
			break
	endswitch

	return 0
End

// ************************** twoP_ImGraphListDisplayedChans **************************************************
// Lists channels displayed in subwindows, excluding RGB
// Last Modified 2025/080/13 by Jamie Boyd
Function/s twoP_ImGraphListDisplayedChans()
	string subwins = removeFromList("GRGB;controlPanel", childwindowList("TwoPScanGraph"))
	variable iSubWin, nSubWins = itemsinList(subwins)
	string chanList="", aSubWin
	for(iSubWin=0; iSubWin<nSubWIns; iSubWin+=1)
		aSubWin = StringFromList(iSubWin,subwins)
		chanList = AddListItem(aSubWin[1,strlen(aSubWin)-1], chanList)
	endfor
	return chanList
end

//************************************** twoP_ImGraphShowAxesProc ******************************************
//  Shows/Hides axes for all subwindows
// Last modified 2025/12/06 by Jamie Boyd
Function twoP_ImGraphShowAxesProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			string subWinList = RemoveFromList("controlPanel", childwindowList("twoPscanGraph"), ";", 0)
			variable iWin, nWins = itemsinlist(subWinList)
			for(iWin =0; iWin < nWins; iWin +=1)
				if(cba.checked)
					ModifyGraph/w=$"twoPscanGraph#" + stringfromlist(iWin,subWinList) nticks=5,noLabel=0
				else
					ModifyGraph/w=$"twoPscanGraph#" + stringfromlist(iWin,subWinList) nticks=0,noLabel=2
				endif
			endfor
			break
	endswitch
	return 0
End

// **************************** twoP_ImGraphRGBCheckProc ******************************************
// Adds or removes RGB image in a a subwindow
// Last Modified 2025/080/13 by Jamie Boyd
Function twoP_ImGraphRGBCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			if(cba.checked)
				SVAR curScan =  root:packages:twoP:examine:curScan
				STRUCT GUIPSubWin_ContentStruct cs
				twoP_ImGraphFillcs(cs, curScan, "RGB")
				GUIPSubWin_Add(cs)
			else
				GUIPSubWin_Remove("twoPscanGraph", "GRGB")
			endif
			break
		case -1: // control being killed
			break
	endswitch

	return 0
End


//******************************** twoP_ImGraphRGBstart *********************************************
// Starts threads that work to update the display of the RGB wave on the scanGraph
//Last Modified: 2026/09/11 by Jamie Boyd
function twoP_ImGraphRGBstart()
	WAVE RGBWave= root:packages:twoP:examine:scanGraph_rgb
	WAVE/WAVE RGBsources =  root:packages:twoP:examine:rgbSources
	WAVE RGBfirstLasts = root:packages:twoP:examine:rgbfirstLasts
	NVAR ThreadGroupID = root:packages:twoP:examine:rgbThreadGroupID
	ThreadGroupID = ThreadGroupCreate(1)
	ThreadStart ThreadGroupID, 0, RGBthread#twoP_examineRGBthread (RGBWave, RGBsources, RGBfirstLasts)
end


//******************************** twoP_ImGraphRGBstop *********************************************
// Releases the threadGroup that updates RGB wave. Needed if you want to change wave size, e.g. 
//Last Modified: 2026/09/11 by Jamie Boyd
function twoP_ImGraphRGBstop()
	NVAR ThreadGroupID = root:packages:twoP:examine:rgbThreadGroupID
	ThreadGroupID = ThreadGroupRelease(ThreadGroupID)
end


// ******************************* twoP_ImGraphRGBPopMenuProc ******************************************
// sets channels for layers(colours) of RGB wave
// Last Modified 2026/07/26 by Jamie Boyd
Function twoP_ImGraphRGBPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR curScan = root:packages:twoP:examine:curScan
			SVAR scanStr=$"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
			variable scanMode= numberbykey ("Mode", scanStr, "=", "\r")
			WAVE/WAVE rgbSources = root:packages:twoP:examine:rgbSources
			string baseName
			variable channel,  toDo=0
			if ((scanMode == kLineScan) || (scanMode == kSingleImage))
				baseName = "root:twoP_Scans:" + curScan + ":" + curScan + "_"
			elseif ((scanMode == kLiveMode) || (scanMode == ktimeSeries) || (scanMode == kZseries))
				baseName = "root:packages:twoP:examine:scanGraph_"
			endif
			strswitch(pa.ctrlName)
				case "RedPopMenu":
					SVAR chanStr = root:packages:twoP:examine:RGB_redChan
					channel=0
					toDo = 1
					break
				case "GreenPopMenu":
					SVAR chanStr = root:packages:twoP:examine:RGB_greenChan
					channel = 1
					toDo = 2
					break
				case "BluePopMenu":
					SVAR chanStr = root:packages:twoP:examine:RGB_blueChan
					channel =2
					toDo = 4
					break
			endswitch
			chanStr = pa.popStr
			
			if (cmpstr (chanStr, "BLACK") ==0)
				rgbSources [channel] = $""
				WAVE RGBWave = root:packages:twoP:examine:scanGraph_rgb
				RGBWave [] [] [channel] =0
				
			else
				rgbSources [channel] = $baseName + chanStr
				NVAR RGB_hasRGB = root:packages:twoP:examine:RGB_hasRGB
				if (RGB_hasRGB)
					NVAR gThreadGroupID = root:packages:twoP:examine:rgbThreadGroupID
					newdatafolder/o :tdata
					variable/G :tdata:toDoG = 7
					ThreadGroupPutDF gThreadGroupID, :tdata
				endif
			endif
			break
		case -1: // control being killed
			break
	endswitch

	return 0
End

//********************************************** twoP_ImGraphHookProc(s) ********************************************************
// This hook function  for the scangraph window shows the value under the mouse pointer when the shift key is held down and the mouse is moved around.
// Also makes sure that info about where the graph was is saved when closing the graph.
// Last modified 2026/06/16 by Jamie Boyd
Function twoP_ImGraphHookProc(s)
	STRUCT WMWinHookStruct &s

	Variable hookResult = 0
	switch(s.eventCode)
		case 0: // Activate
			break
		case 1: // Deactivate
			break
		case 2: // Kill
			WC_WindowCoordinatesSave(s.WinName)
			hookResult = 0
			break
		case 4: // Mouse Moved
			// if shift. show value at position under mouse for any scan
			// if dynamic ROI is checked, do ROI for area under cursor, for time and z series
			NVAR dodROI = root:packages:twoP:examine:doDROI
			if((dodROI) ||(s.eventMod == 2))
				NVAR DROIRad = root:Packages:twoP:examine:DROIRad
				variable xpos = AxisvalFromPixel(s.winName, "bottom", s.mouseLoc.h)
				variable ypos =  AxisvalFromPixel(s.winName, "left", s.mouseLoc.v)
				SVAR curScan = root:Packages:twoP:examine:CurScan
				SVAR scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
				variable scanMode = numberbykey("Mode", scanStr, "=", "\r")
				variable xPixSIze = numberbykey("xPixSize", scanStr, "=", "\r")
				variable xOffset = numberbykey("XOffset", scanStr, "=", "\r")
				variable xPixPos = round((xpos - xOffset)/xPixSIze)
				variable yPixSize = numberbykey("yPixSize", scanStr, "=", "\r")
				variable pixHeight = numberbykey("PixHeight", scanStr, "=", "\r")
				variable yOffset = numberbykey("YOffset", scanStr, "=", "\r")
				variable yPixPos = round((yPos - yOffset)/yPixSize)
				variable pixWidth = numberbykey("PixWidth", scanStr, "=", "\r")
				if(!((((yPixPos > 0) && (yPixPos < PixHeight)) && (xPixPos > 0)) &&(xPixPos < PixWidth)))
					return 1
				endif
				string aChan
				variable iChan, nChans, chanValue
				string SubWinList = childwindowlist("twoPscanGraph")
				// shift-click  - value under mouse
				if(s.eventMod == 2)
					SVAR selImChans = root:packages:twoP:examine:scanGraphSelchans
					nChans = itemsinlist(selImChans, ",")
					for(iChan =0; iChan < nChans; iChan +=1)
						aChan = stringfromList(iChan, selImChans, ",")
						if((scanMode == kTimeSeries) ||(ScanMode == kZseries)) // 3D image, only a plane displayed at a time
							WAVE thescanwave  = $"root:Packages:twoP:examine:scanGraph_" + aChan
						else  // for 2D images, scan is scan
							WAVE thescanwave = $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
						endif
						if(DROIrad== 0)
							chanValue = thescanwave [xPixpos] [yPixpos]
						else
							imagestats/G={xpixpos -DROIrad , xPixpos +  DROIrad, yPixpos -DROIrad, yPixpos +DROIrad}/M =1 thescanwave
							chanValue = V_avg
						endif
						if(WhichListItem("G" + aChan, SubWinList, ";") > -1)
							TextBox/W = $"twoPscanGraph#G" + aChan/C/N=PosText/F=0/A=LT/X=0.00/Y=0.00 aChan + ": " + num2str(chanValue)
						endif
					endfor
				endif
				if (dodROI && ((scanMode == kTimeSeries) || (ScanMode == kZseries))) // do dynamic ROI for 3D scans only
					SVAR DROISelChans = root:Packages:twoP:examine:DROISelChans
					string chanList = DROISelChans
					
					string scanChans = StringByKey("imChanDesc", scanStr, "=", "\r")
					variable doRatio =0
					if(WhichListItem("ratio", chanList, ",") > -1)
						chanList = RemoveFromList("ratio",chanList, ",")
						SVAR TopChan = root:packages:twoP:examine:DROITopChan
						SVAR BottomChan = root:packages:twoP:examine:DROIBottomChan
						if ((WhichListItem(topChan, scanChans , ",") > -1) && (WhichListItem(BottomChan, scanChans , ",") > -1))
							doRatio=1							
							if(WhichListItem(topChan, chanList , ",") == -1)
								chanList = AddListItem(topChan, chanList, ",")
							endif
							WAVE topWave=$"root:packages:twoP:examine:DROI_" + TopChan
							if(WhichListItem(BottomChan, chanList , ",") == -1)
								chanList = AddListItem(BottomChan, chanList, ",")
							endif
							WAVE bottomWave=$"root:packages:twoP:examine:DROI_" + BottomChan
							WAVE dROIratioWave = root:packages:twoP:examine:DROI_ratio
						endif
						
					endif
					
					variable iFrame, nFrames = NumberByKey("numFrames", scanStr, "=", "\r")
					nChans = itemsInList(chanList, ",")
					for(iChan=0;iCHan < nCHans; iCHan +=1)
						aChan=stringFromList(iChan, chanList, ",")
						WAVE scanWave=$"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
						WAVE dROIwave=$"root:packages:twoP:examine:DROI_" + aChan
						if(DROIrad== 0)
							For(iFrame=0; iFrame < nFrames; iFrame+= 1)
								dROIwave [iFrame]=scanWave [xPixPos] [yPixPos] [iFrame]
							endfor
						else
							For(iFrame=0; iFrame < nFrames; iFrame+= 1)
								imagestats/G={xpixpos -DROIrad , xPixpos +  DROIrad, yPixpos -DROIrad, yPixpos +DROIrad}/P=(iFrame)/M=1 scanWave
								dROIwave [iFrame] =V_Avg
							endfor
						endif
					endfor
					if(doRatio)
						dROIratioWave = topWave/bottomWave
					endif
				endif	
			endif

			break
			hookResult =1
		case 5: //mouse up
			break
		case 11: // keyboard
			if((s.keycode ==44) ||(s.keycode == 46)) // comma, for z-plane -1, period, for z-plane +1
				STRUCT WMButtonAction ba
				if(s.keycode ==44)
					ba.ctrlname = "PrevFrame"
				else
					ba.ctrlname = "NextFrame"
				endif
				ba.eventCode =2
				twoP_MovieNextPrevious(ba)
				hookResult =1
			endif
			break
	endswitch
	return hookResult		// 0 if nothing done, else 1
End


// ******************************** twoP_ImGraphRemoveTrace ******************************************
// Removes a trace that may be present from all of the subwindow of the scan graph
// Last modified: 2026/09/10 by Jamie Boyd
function twoP_ImGraphRemoveTrace(theYtrace)
	wave theYtrace
	
	string subWinList = removeFromList("controlPanel", ChildWindowList("twoPscanGraph"))
	variable iSubWin, nSubwins=itemsinlist (subWinList)
	for (iSubwin=0; iSubWin < nSubWins; iSubWin +=1)
		RemoveFromGraph /W=$"twoPScanGraph#" + stringfromlist (iSubWin, subWinList) /Z $nameofwave (theYtrace)
	endfor
end



//******************************************************************************************************
// ----------------------------- Code for making and altering traces graph -----------------------------
//******************************************************************************************************


//******************************************* twoP_TracesGraphShowProc ***********************************************************
// Brings the traces graph to the front, or makes it if it doesn't exist.
// Last Modified: 2026/09/11 by Jamie Boyd
Function twoP_TracesGraphShowProc(ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			SVAR curScan = root:packages:twoP:examine:curScan
			twoP_TracesGraphNew(curScan)
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End


// ****************************************** twoP_TracesGraphNew *********************************************
// Makes the Nidaq traces graph, where ephysiology and ROIs/ Linescan averages are displayed. 
// Last Modified: 2026/09/11 by Jamie Boyd
Function twoP_TracesGraphNew(curScan)
	string curScan
	
	variable isNew // if making graph from scratch, this will be set to 1, 0 for revamping an existing graph
	DoWindow/F twoP_TracesGraph
	if(V_Flag) // window already exists
		DoWindow/T twoP_TracesGraph,  curScan + " Traces"
		string OnGraph = guiplistWavesFromGraph("twoP_TracesGraph" , "*", 1, 0, "")
		isNew =0
	else
		display/N=twoP_TracesGraph/k=1 as curScan + " Traces"
		WC_WindowCoordinatesRestore("twoP_TracesGraph")
		SetWindow twoP_TracesGraph hook(infoHook)= twoP_UtilSaveWinPosHook, hookevents = 2
		isNew=1
	endif
	SVAR ScanInfo = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	string ePhysWaves=""
	// ePhys channels existing for this scan -
	string ePhysChans = StringByKey("ePhysChanDesc", ScanInfo, "=", "\r")
	string roiWaves = GUIPListObjs("root:twoP_Scans:" + CurScan, 1, "*avg*", 0, "") 
	string ratioWaves = GUIPListObjs("root:twoP_Scans:" + CurScan, 1, "*ratio*", 0, "")
	variable nEphysChans=itemsinList(ePhysChans, ",")
	variable nROIWaves=itemsinlist(roiWaves, ";")
	variable nRatioWaves = itemsinlist(ratioWaves, ";")
	// ePhys channels each get their own axis, ROIs share an axis, ratios share an axis
	variable nAxes=itemsinlist(ePhysChans, ",")
	if(nROIWaves > 0)
		nAxes +=1
	endif
	if(nRatioWaves > 0)
		nAxes +=1
	endif
	variable axisFrac =(1-.02*(nAxes-1))/nAxes
	// append ePhys chans, each in own axis
	variable iChan, iAxis
	string aChan, traceName
	for(iChan=0;iChan < nEphysChans;iChan +=1)
		aChan = stringFromList(iChan, ePhysChans, ",")
		traceName = curScan + "_" + aChan
		WAVE traceWave =  $"root:twoP_Scans:" + curScan + ":" + traceName
		appendtograph/W=twoP_TracesGraph/L= $"L_" + aChan traceWave
		modifygraph/W=twoP_TracesGraph rgb($traceName) =(0,0,0), mode($traceName) = 0
		ModifyGraph freePos($"L_" + aChan)={0,bottom}
		label $"L_" + aChan  aChan +  "(\\U)"
		ModifyGraph lblPos($"L_" + aChan)= 45
		ModifyGraph/W=twoP_TracesGraph axisEnab($"L_" +  aChan)={(iChan * axisFrac) +(iChan * .01) ,((iChan + 1) * axisFrac) +(iChan * .01)}
	endfor
	
	variable red, green, blue
	// append ROI averages on two axes(delta effed(Left) or not(right)) that share axis space
	if(nROIWaves > 0)
		iAxis = nEphysChans
		for(iChan=0;iChan < nROIWaves;iChan +=1)
			aChan = stringFromList(iChan, roiWaves, ";")
			WAVE traceWave = $"root:twoP_Scans:" + CurScan + ":" + aChan
			red = numberbykey("Red", note(traceWave))
			green = numberbykey("Green", note(traceWave))
			blue = numberbykey("Blue", note(traceWave))
			if((numberbykey("deltafed", note(traceWave))) == 0)
				appendtograph /W=twoP_TracesGraph/C=((red),(green),(blue))/L=ROIL/B=Bottom traceWave
			else
				appendtograph /W=twoP_TracesGraph/C=((red),(green),(blue))/R=ROIR/B=Bottom traceWave
			endif
		endfor
		if(WhichListItem("ROIL", axislist("twoP_TracesGraph"), ";") >-1)
			ModifyGraph/W=twoP_TracesGraph axisEnab(ROIL)={(iAxis * axisFrac) +(iAxis * .01) ,((iAxis + 1) * axisFrac) +(iAxis * .01)}
			ModifyGraph /W=twoP_TracesGraph freePos(ROIL)={0,bottom}, lblPos(ROIL)=45, tick(ROIL)=0
			Label ROIL "\\Z12Raw 12 bit A/D"
		endif
		if(WhichListItem("ROIR", axislist("twoP_TracesGraph"), ";") >-1)
			ModifyGraph/W=twoP_TracesGraph axisEnab(ROIR)={(iAxis * axisFrac) +(iAxis * .01) ,((iAxis + 1) * axisFrac) +(iAxis * .01)}
			ModifyGraph/W=twoP_TracesGraph freePos(ROIR)={0,kwFraction}, lblPos(ROIR)=45, tick(ROIR)=0
			Label ROIR  "\\Z12Delta F/F"
		endif
	endif
	
	//append Ratio averages on one axis 
	if(nRatioWaves> 0)
		iAxis +=1
		for(iChan=0;iChan < nROIWaves;iChan +=1, iAxis +=1)
			aChan = stringFromList(iChan, ratioWaves, ";")
			WAVE traceWave = $"root:twoP_Scans:" + CurScan + ":" + aChan
			red = numberbykey("Red", note(traceWave))
			green = numberbykey("Green", note(traceWave))
			blue = numberbykey("Blue", note(traceWave))
			appendtograph /W=twoP_TracesGraph/C=((red),(green),(blue))/L=RATIOAxis/B=Bottom traceWave
		endfor
		ModifyGraph/W=twoP_TracesGraph axisEnab(RATIOAxis)={(iAxis * axisFrac) +(iAxis * .01) ,((iAxis + 1) * axisFrac) +(iAxis * .01)}
		ModifyGraph freePos(RATIOAxis)={0,bottom},  lblPos(RATIOAxis)=45
		Label RATIOAxis  "\\Z12Ratio"
	endif
	if(isNew)
		// Set the margins of the graph
		ModifyGraph /W=twoP_TracesGraph margin(left)=50,margin(bottom)=30,margin(top)=10,margin(right)=50
		Label bottom "\\Z12Time(\\U)"
		ModifyGraph/W=twoP_TracesGraph lblLatPos(bottom)=-15
		// Set tick lengths for all axes
		ModifyGraph /W=twoP_TracesGraph btLen=2
		ModifyGraph /W=twoP_TracesGraph stLen=1
		ModifyGraph /W=twoP_TracesGraph ftLen=2
		
		// control bar and controls
		NewPanel/HOST=#/EXT=3/W=(0,50,460,0) /K=2  as "Controls"
		SetVariable FSetVar,pos={11.00,3.00},size={202.00,18.00}
		SetVariable FSetVar,title="Set \"F \" from first n points",fSize=12,format="n=%g"
		SetVariable FSetVar,limits={1,inf,1},value=root:Packages:twoP:examine:ffordeltaf
		CheckBox CursorCheck,pos={11.00,26.00},size={132.00,16.00},proc=twoP_ROIcursorCheckProc
		CheckBox CursorCheck,title="set \"F\" from cursors",fSize=12,value=0
		PopupMenu ROIPopup,pos={217.00,2.00},size={105.00,20.00},proc=twoP_ROIdoDeltaFProc
		PopupMenu ROIPopup,title="Do Delta F/F",fSize=12
		PopupMenu ROIPopup,mode=0,value=#"twoP_ROIlistAvgs(root:packages:twoP:examine:curScan, 1, 1)"
		PopupMenu UnDoROIPopup,pos={330.00,2.00},size={120.00,20.00},proc=twoP_ROIunDoDeltaFProc
		PopupMenu UnDoROIPopup,title="Undo Delta F/F",fSize=12
		PopupMenu UnDoROIPopup,mode=0,value=#"twoP_ROIlistAvgs(root:packages:twoP:examine:curScan, 2, 1)"
		PopupMenu DeleteROIPopMenu,pos={217.00,24.00},size={121.00,20.00},proc=twoP_ROIdeleteProc
		PopupMenu DeleteROIPopMenu,title="Delete ROI Avg",fSize=12
		PopupMenu DeleteROIPopMenu,mode=0,value=#"twoP_ROIlistAvgs(root:packages:twoP:examine:curScan, 3, 1)"
		CheckBox AndROICheck,pos={346.00,26.00},size={79.00,16.00},title="and its ROI"
		CheckBox AndROICheck,fSize=12,value=0
		RenameWindow #,controlPanel
		SetActiveSubwindow ##

		// Aply saved settings for size, position
		WC_WindowCoordinatesRestore("twoP_TracesGraph")//ApplyWinPosStr("twoP_TracesGraph")
		// set the hook function to save positions
		SetWindow twoP_TracesGraph hook(SavePosHook)= SaveWinPosStrHook, hookevents = 0
	endif

	// remove old traces
	if(!(isNew)) // remove old traces
		variable it, nt = itemsinlist(OnGraph, ";")
		for(it =0; it < nt; it += 1)
			removefromgraph/w=twoP_TracesGraph $stringfromlist(it, OnGraph)
		endfor
	endif

end
	
//************************************** twoP_TracesGraphShareAxes ****************************************************************
// Adjust the axes on the twoP Traces Graph to share axis space, if necessary
// call after adding or removing traces
// Last modified 2026/09/10 by Jamie Boyd
Function twoP_TracesGraphShareAxes()
	
	variable hasLeftROI =0
	variable hasRightROI =0
	string Axes = removefromList("bottom", axisList("twoP_TracesGraph"))
	if(whichListItem("ROIR", Axes) > -1)
		hasRightROI =1
	endif
	if(whichListItem("ROIL", Axes) > -1)
		hasLeftROI =1
	endif
	variable hasBothROI = hasRightROI && hasLeftROI
	variable iAxis, nAxes = itemsinList(Axes)
	if(hasBothROI)
		nAxes -=1
		Axes = removefromList("ROIR",Axes)
	endif
	variable axisFrac =(1-.02*(nAxes-1))/nAxes
	string anAxis
	for(iAxis =0; iAxis < nAxes; iAxis +=1)
		anAxis = stringfromlist(iAxis, Axes)
		ModifyGraph/W=twoP_TracesGraph axisEnab($anAxis)={(iAxis * axisFrac) +(iAxis * .01) ,((iAxis + 1) * axisFrac) +(iAxis * .01)}
		if((cmpStr(anAxis, "ROIL") ==0) &&(hasBothROI))
			ModifyGraph/W=twoP_TracesGraph axisEnab(ROIR)={(iAxis * axisFrac) +(iAxis * .01) ,((iAxis + 1) * axisFrac) +(iAxis * .01)}
		endif
	endfor
end



//***************************************************************************************************************
// ----------------------  Code for the Traces Graph Control Panel for working with ROIs ------------------------
//***************************************************************************************************************


//******************************************* twoP_ROIcursorCheckProc ***********************************************************
// Puts cursors on the first ROI avg in the twoP Traces Graph, for the purpose of defining a baseline time
// Last modified 2026/09/10 by Jamie Boyd
Function twoP_ROIcursorCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			if (cba.checked)
				string firstTrace=twoP_TraceFindOnAxis ("twoP_TracesGraph", "ROIL")
				Cursor/P/W= twoP_TracesGraph A, $firstTrace,  0
				Cursor/P/W= twoP_TracesGraph B, $firstTrace, 5
			else
				cursor/K A
				cursor/K B
			endif
			break
	endSwitch
End


//******************************************************************************************************
// Lists ROI avgs for the current scan. List can be limited to ROI avgs that have been deltaF/F processed or unprocessed. If all ROI avgs are listed, list includes ROI ratios
// Last modified 2026/09/111 by Jamie Boyd
Function/s twoP_ROIlistAvgs(ScanName, deltaFed, isForMenu)
	string ScanName
	variable deltaFed		// 1 if listing waves that have NOT been detlafed, 2 if listing waves that have been deltafed, 3 if listing all ROIs
	variable isForMenu		// set if used in a menu
	string BaseFolder = "root:twoP_Scans:"
	string AvgList = GUIPListObjs("root:twoP_Scans:" + ScanName , 1, "*avg*",0, "")
	variable ii, numAvgs = itemsinlist (AvgList, ";")
	string outlist = ""
	variable beenDeltafed
	if ((cmpstr (AvgList [0,3], "\M1(")) == 0)
		return AvgList
	endif
	for (ii =0; ii < numAvgs; ii+=1)
		Wave theAvg = $"root:twoP_Scans:" + ScanName + ":"  + stringfromlist (ii, AvgList)
		beenDeltafed = numberbykey ("DeltaFed", note  (theAvg))
		if (deltafed&1)
			if (beenDeltafed == 0)
				outlist += nameofwave (theAvg) + ";"
			endif
		endif
		if (deltafed&2)
			if (beenDeltafed == 1)
				outlist += nameofwave (theAvg) + ";"
			endif
		endif
	endfor
	// if listing all ROIs avgs, also list 2-channel ratios
	if (deltaFed == 3)
		AvgList= GUIPListObjs("root:twoP_Scans:" + ScanName , 1, "*ratio*", 0, "")
		if (cmpstr (AvgList [0,3], "\M1(") != 0)
			numAvgs = itemsinlist (AvgList, ";")
			for (ii=0; ii<numAvgs; ii+=1)
				WAVE theAvg= $"root:twoP_Scans:" + ScanName + ":" + stringfromlist (ii, AvgList)
				outlist += nameofwave (theAvg) + ";"
			endfor
		endif
	endif
	if (isForMenu)
		if (Itemsinlist (outlist, ";") == 0)
			outlist = "\\M1(No ROI Avgs"
		elseif (Itemsinlist (outlist, ";") > 1)
			outlist +=  "All ROI Avgs"
		endif
	endif
	return outlist
end


//******************************************** twoP_ROIdoDeltaFProc ******************************************************
// Does deltaF/F for an ROI avg wave or list of ROI avg waves
// Last modified 2026/09/11 by Jamie Boyd
Function twoP_ROIdoDeltaFProc (pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			string RoiList	// Will contain a list of ROIs, if select all is chosen. Otherwise, contains the name of the chosen ROI
			SVAR curscan = root:Packages:twoP:examine:curscan
			variable bstart, bend
			ControlInfo /W=twoP_TracesGraph#controlPanel CursorCheck
			if (V_Value == 1) // then taking baseline from between cursors
				if ((cmpStr (CsrInfo(A, "twoP_tracesGraph"), "") ==0) || (cmpStr (CsrInfo(B, "twoP_tracesGraph"), "") ==0))
					doAlert 0, "Put the cursors on the graph if using cursors to set baseline"
					return 1
				endif
				bstart = min ((pcsr(A  , "twoP_tracesGraph")), (pcsr(B  , "twoP_tracesGraph" )))
				bend = max ((pcsr(A  , "twoP_tracesGraph" )), (pcsr(B  , "twoP_tracesGraph" )))
			else		// taking baseline from first xpoints
				NVAR ffordeltaf = root:Packages:twoP:examine:ffordeltaf
				bstart = 0
				bend = ffordeltaf -1
			endif
			// set roi list, or single roi
			if ((cmpstr (pa.popStr, "All ROI Avgs", 0))==0)
				RoiList = twoP_ROIlistAvgs (curScan, 1, 0)
			else
				RoiList = pa.popStr + ";"
			endif
			// get info for ROI right axis (used for deltaeffed ROIs)
			variable hasROIR =0
			variable axStart, axEnd
			string tempInfostr
			if ((cmpstr (AxisInfo("twoP_TracesGraph", "ROIR"), "")) != 0)
				hasROIR =1
			else
				tempInfostr= stringByKey("axisEnab(x)", axisinfo ("twoP_TracesGraph", "ROIL"),"=", ";")
				sscanf tempInfostr, "{%f,%f}", axStart, axEnd
				hasROIR =0
			endif
			// iterate through ROIs (though there may be only 1)
			variable iROI, nRois = itemsinList (RoiList)
			string roiName
			variable baseLine // calculated baseline value
			string RecStr // recreation string for trace
			for (iROI =0 ; iROI < nRois; iROI += 1)
				// apply deltaF/F to roiAvgwave
				roiName =  stringfromlist (iROI, RoiList)
				WAVE roiAvgwave = $"root:twoP_Scans:" + curscan + ":" + roiName
				baseline = mean(roiAvgwave, pnt2x(roiAvgwave,bstart), pnt2x(roiAvgwave,bend))
				roiAvgwave = (roiAvgwave - baseline)/baseline
				// get recreation string for ROI appearance
				RecStr = TraceInfo("twoP_TracesGraph", roiName, 0)
				// remove ROI and re-append to ROIR right axis
				removefromgraph  /W=twoP_TracesGraph $roiName
				appendtograph /W=twoP_TracesGraph/R=ROIR/B=Bottom roiAvgwave
				// make roi look like it did using recreation string
				twoP_TraceCopyAppearance (RecStr, "twoP_TracesGraph", roiName)
				// update info in wavenote for ROI avg
				tempInfostr = ReplaceNumberByKey("deltafed", note (roiAvgwave), 1 )
				tempInfostr = ReplaceStringByKey ( "baseline", tempInfostr, num2str(baseline))
				Note/K roiAvgwave, tempInfostr
			endfor
		if (!hasROIR)
			ModifyGraph /W=twoP_TracesGraph axisEnab(ROIR)={axStart,axEnd}
			ModifyGraph/W=twoP_TracesGraph freePos(ROIR)={0,kwFraction}, lblPos(ROIR)=45
			Label ROIR "\\Z12Delta F/F"
		endif
			break
	endSwitch
	return 0
end


//************************************************************ twoP_ROIunDoDeltaFProc ******************************************
// Undo the delta F /F transformation,using the baseline value stored in the ROI's wavenote. Also take ROI off of right axis on traces graph and put it on left axis
// Last modified 2026/09/11 by Jamie Boyd
Function twoP_ROIunDoDeltaFProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR curscan = root:Packages:twoP:examine:curscan
			string RoiList	// Will contain a list of ROIs, if select all is chosen. Otherwise, contains the name of the chosen ROI
			if ((cmpstr (pa.popStr, "All ROI Avgs", 0))==0)
				RoiList = twoP_ROIlistAvgs (curScan, 2, 0)
			else
				RoiList = pa.popStr + ";"
			endif
			// see if Left axis for un-deltaEffed ROIs is present
			variable hasRLOI
			string tempInfoStr
			variable axStart, axEnd
			if ((cmpstr (AxisInfo("twoP_TracesGraph", "ROIL"), "")) != 0)
				hasRLOI =1
			else
				hasRLOI = 0	// get axis position from Right to use with new Left axis
				tempInfoStr = stringByKey("axisEnab(x)", axisinfo ("twoP_TracesGraph", "ROIR"),"=", ";")
				sscanf tempInfoStr, "{%f,%f}", axStart, axEnd
			endif
			// iterate through ROI averages
			variable iROI, nROIS = itemsInList(RoiList, ";")
			variable  baseline
			String roiName
			string RecStr
			for (iROI =0; iROI < nROIs; iROI +=1)
				roiName = stringfromlist (iROI, RoiList)
				WAVE roiwave = $"root:twoP_Scans:" + curscan + ":" + roiName
				// get saved baseline value and use it to undo deltaEffOverEff
				baseline = numberbykey ("baseline", note (roiwave))
				roiwave = (roiwave * baseline) + baseline
				// remove ROIavg and re-add it to Left Axis
				RecStr = TraceInfo("twoP_TracesGraph", nameofwave (roiwave), 0)
				removefromgraph  /W=twoP_TracesGraph $nameofwave (roiwave)
				appendtograph /W=twoP_TracesGraph/L=ROIL/B=Bottom roiwave
				// make roi look like it did using recreation string
				twoP_TraceCopyAppearance (RecStr, "twoP_TracesGraph", roiName)
				// update info in wavenote for roi
				tempInfoStr = ReplaceNumberByKey("deltafed", note (roiwave), 0) + "baseline:" + num2str (baseline) + ";"
				tempInfoStr = RemoveByKey("baseline", tempInfoStr)
				note/K roiwave, tempInfoStr
			endfor
			if (!(hasRLOI))
				ModifyGraph /W=twoP_TracesGraph axisEnab(ROIL)={axStart,axEnd}
				ModifyGraph/W=twoP_TracesGraph freePos(ROIL)={0,kwFraction}, lblPos(ROIL)=45
				Label ROIL "\\Z12Raw 12 bit A/D"  
			endif
			break
	endSwitch
	return 0
end


//**************************************** twoP_ROIdeleteProc *************************************************************
// Deletes an ROIavg and optionally its associated ROIwave(s)
// Last modified 2026/09/10 by Jamie Boyd
Function twoP_ROIdeleteProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			WAVE/t RoiListWave = root:Packages:twoP:examine:RoiListWave
			WAVE RoiListSelWave = root:Packages:twoP:examine:RoiListSelWave
			string RoiList	// Will contain a list of ROIs, if select all is chosen. Otherwise, contains the name of the chosen ROI
			SVAR curscan = root:Packages:twoP:examine:curscan
			variable DelROI
			controlinfo /W=twoP_TracesGraph#controlPanel AndROICheck
			DelRoi = V_Value
			if ((cmpstr (pa.popStr, "All Roi Avgs"))==0)
				RoiList = twoP_ROIlistAvgs (curScan, 3, 0)
			else
				RoiList = pa.popStr
			endif
			variable ii, numRois = itemsinList (RoiList)
			variable iR, nR = dimsize (RoiListWave, 0), foundROI
			string ROIBase
			FOR (ii =0; ii < numRois; ii+=1)
				WAVE/Z roiAvgwave = $"root:twoP_Scans:" + curscan + ":" + stringfromlist (ii, RoiList)
				if (waveExists (roiAvgwave))	
					// remove average from traces graph
					removefromgraph /W=twoP_TracesGraph/Z $nameofwave (roiAvgwave)
					// Get ROI from wave note before killing wave
					ROIBase = stringbykey ("ROI", note (roiAvgwave))
					GUIPKillDisplayedWave (roiAvgwave)
					// Delete ROI if requested by user
					if (DelRoi)
						WAVE/z ROIYWave = $"root:twoP_ROIS:" + ROIBase + "_y"
						WAVE/z ROIXWave = $"root:twoP_ROIS:" + ROIBase + "_x"
						if (waveExists(ROIYWave) || WaveExists (ROIXWave))
							twoP_ImGraphRemoveTrace(ROIYWave)
							GUIPKillDisplayedWave (ROIYWave)
							GUIPKillDisplayedWave (ROIXWave)
							// remove ROI from list
							for (foundROI =0, iR =0; iR < nR && foundROI ==0; iR += 1)
								if (cmpStr (ROIBase,  RoiListWave [iR]) == 0)
									deletepoints (iR), 1, RoiListWave, RoiListSelWave
									foundROI =1
								endif
							endfor
						endif
					endif
				endif
			endfor
			twoP_TracesGraphShareAxes ()
			break
	endSwitch
End


//***************************************************************************************************************
// ------------------------------------  Marquee Functions to do Square ROIs ---------------------------------------
//***************************************************************************************************************


//  ********************************* twoP_Set_Dark_Fluorescence *****************************************
// Set_Dark_Fluorescence grabs the graph marquee and sets some values a) in the Examine globals folder and
// B) in the note of the current scan. These values will be used to subtract dark fluorescence in the ROI functions. 
// Only left and right are saved for line scan, setting the globals for top and bottom in the examine folder to
// NaN, to prevent using line scan dark area for an image scan
// Last Modified 2026/09/10 by Jamie Boyd
Function twoP_ROIsetDarkFluorescence()

	GetMarquee/k left,bottom
	variable/G root:packages:twoP:examine:darkL = min (v_left, v_right)
	variable/G root:packages:twoP:examine:darkR = max (v_left, v_right)
	variable/G root:packages:twoP:examine:darkB = min (v_Bottom, V_top)
	variable/G root:packages:twoP:examine:darkT = max (V_Bottom, v_top)
	NVAR darkL = root:packages:twoP:examine:darkL
	NVAR darkR = root:packages:twoP:examine:darkR
	NVAR darkB = root:packages:twoP:examine:darkB
	NVAR darkT =  root:packages:twoP:examine:darkT
	// set darkT and darkB to NaN for linescan
	SVAR curscan = root:Packages:twoP:examine:CurScan
	SVAR scanNote = $"root:twoP_Scans:" + curscan  + ":" + curScan +  "_info"
	variable scanMode= NumberByKey("mode", scanNote, "=", "\r")
	if (scanMode == kLineScan)
		darkB = NaN
		darkT = NaN
	endif
	// save in scan note as well as globals
	if (scanMode != kLiveMode)
		ScanNote = ReplaceNumberByKey("darkL", ScanNote, darkL, "=", "\r")
		ScanNote = ReplaceNumberByKey("darkR", ScanNote, darkR, "=", "\r")
		if (scanMode != kLineScan)
			ScanNote = ReplaceNumberByKey("darkT", ScanNote, darkT, "=", "\r")
			ScanNote = ReplaceNumberByKey("darkB", ScanNote, darkB, "=", "\r")
		endif
	endif
end


//********************************************* twoP_ROIdoMarquee *********************************************************
// Graph marquee function to make a square ROI from the graph marquee coordinates and make an ROI avg from the current scan.
// Last modified 2026/09/10 by Jamie Boyd
Function twoP_ROIdoMarquee()
	
	// Get dark values if shift key is held down
	variable getDark = ((getkeystate(0) & 4) == 4)
	// for linescans, command/ctrl key for boxCar averaging
	variable doBCavg = ((getKeyState (0) & 1) == 1)
	// get marquee values for left and bottom axes
	GetMarquee/K left, bottom
	// check that marquee is on the scan Graph
	if (cmpStr (stringfromlist (0, S_marqueeWin, "#"), "twoPScanGraph") != 0)
		doalert 0, "This function only works with the current scan displayed on twoPhoton Scan Graph."
		return 1
	endif
	// Get current scan and get scan note
	SVAR curscan = root:Packages:twoP:examine:CurScan
	SVAR ScanNote = $"root:twoP_Scans:" + curscan  + ":" + curScan +  "_info"
	// check scan mode
	variable scanMode = numberByKey ("Mode", scanNote, "=", "\r")
	if (!(((scanMode == kLineScan) || (scanMode == kTimeSeries)) || (scanMode == kZseries)))
		doalert 0, "This function only works with a time series, a Z- series,  or a Line Scan."
		return 1
	endif
	// put marquee coordinates in local variables, checking max and min in cases axes are inverted
	variable roi_left, roi_right, roi_bottom, roi_top
	roi_left = min (V_left, V_right)
	roi_right = max (V_left, V_right)
	roi_bottom = min (V_Top, V_bottom)
	roi_top = max (V_Top, V_bottom)
	// check dark fluorescence, first check scan info and then check global variables
	STRUCT RectF darkRect
	darkRect.top = Nan
	darkRect.left = Nan
	darkRect.bottom = Nan
	darkRect.right = Nan
	if (getDark)
		darkRect.left = numberbykey ("DarkL", scanNote, "=", "\r")
		darkRect.right = numberbykey ("DarkR", scanNote, "=", "\r")
		if (scanMode != kLineScan)
			darkRect.top = numberbykey ("DarkT", scanNote, "=", "\r")
			darkRect.bottom = numberbykey ("DarkB", scanNote, "=", "\r")
		endif
		if (((numtype (darkRect.bottom) ==2) || (numtype (darkRect.top) ==2)) || ((scanMode != kLineScan) && ((numtype (darkRect.left) ==2) || (numtype (darkRect.right) ==2))))  // dark not set for this scan, so set it from globals
			NVAR/Z darkLG = root:packages:twoP:examine:darkL
			NVAR/Z darkRG = root:packages:twoP:examine:darkR
			if (scanMode != kLineScan)
				NVAR/Z darkBG = root:packages:twoP:examine:darkB
				NVAR/Z darkTG = root:packages:twoP:examine:darkT
			endif
			if	((!NVAR_Exists(darkTG)) || (!NVAR_Exists(darkBG)) || ((scanMode != kLineScan) && ((!NVAR_Exists(darkLG)) || (!NVAR_Exists(darkRG)))))
				doAlert 0, "No dark region has been set."
				return 1
			endif
			darkRect.bottom = darkBG
			darkRect.top = darkTG
			ScanNote = ReplaceNumberByKey("darkB", scanNote, darkRect.bottom, "=", "\r")
			ScanNote = ReplaceNumberByKey("darkT", scanNote, darkRect.top, "=", "\r")
			if (scanMode != kLineScan)
				darkRect.left = darkLG
				darkRect.right = darkRG
				ScanNote = ReplaceNumberByKey("darkL", scanNote, darkRect.left, "=", "\r")
				ScanNote = ReplaceNumberByKey("darkR", scanNote, darkRect.right, "=", "\r")
			endif
		endif
	endif
	// check box car averaging for line scans
	variable BCwidth=0
	if ((scanMode == kLineScan) && (doBCavg))
		BCwidth = round ((ROI_Top - ROI_bottom)/ numberbykey ("LineTime", scanNote, "=", "\r"))
		if (BCWidth == 0)
			doBCavg = 0
		elseif (mod (BCWIdth,2) ==0)
			BCWidth += 1
		endif
	endif
	// get which channel to use based on which subWindow marquee was drawn on
	// subwin is named G + channel name
	string subwin, chStr
	subwin = stringfromlist (1, S_marqueeWin, "#")
	chStr = "_" + subwin [1,strlen (subwin) -1]	// the [1, gets rid of the G at the beginning
	// reference channel waves -  if on the RGB subwin, then  do ratio
	variable isRatio
	if (cmpStr (chStr, "_RGB") == 0)
		SVAR topChan = root:packages:twoP:examine:ROITopChan
		SVAR bottomChan = root:Packages:twoP:examine:ROIbottomChan
		Wave/z topWave = $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + topChan
		Wave/z bottomWave = $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + bottomChan
		if (!(WaveExists (topWave) && (waveExists (bottomWave))))
			doAlert 0, "Top or bottom waves for ratio imaging were not found."
			return 1
		endif
		isRatio =1
	else
		WAVE chWave = $"root:twoP_Scans:" + curScan + ":" + curScan + chStr
		if (!(WaveExists (chWave)))
			doAlert 0, "Could not find wave for the channel, " + curScan + chStr
			return 1
		endif
		isRatio = 0
	endif
	//Find the first free name for the ROI and make the ROI wave
	if (!(dataFolderExists ("root:twoP_ROIs")))
		newdatafolder root:twoP_ROIs
	endif
	variable ii
	For (ii=0; WaveExists($"root:twoP_ROIs:"  + curScan +  "_R" + num2str (ii) + "_y"); ii += 1)
	Endfor
	variable ROINum = ii
	String ROIBaseName =  "root:twoP_ROIs:"  + curScan + "_R" + num2str (ROINum)
	variable red, green, blue
	variable NumFrames
	GUIPrgbGetter (ROINum, red, green, blue)	// automatically sets color for the ROI based on ROI number
	make/n= 5 $ ROIBaseName + "_x", $ROIBaseName + "_y"
	WAVE RoiXWave = $ROIBaseName + "_x"
	WAVE RoiYWave = $ROIBaseName + "_y"
	if (scanMode == kLineScan)
		numFrames =  numberbykey ("PixHeight", ScanNote, "=", "\r")
		Note RoiXWave, "WaveType:ROIlinescan;" + "Red:" + num2str (red) + ";Green:" + num2str (green) + ";Blue:" + num2str (blue) + ";"
		variable bottomMost = numberbykey ("yPos", scanNote, ":", "\r")
		variable TopMost = BottomMost + (numberbykey ("PixHeight", scanNote, ":", "\r")-2) * numberbykey ("LineTime", scanNote, ":", "\r")
		ROIxWave [0,1] = roi_left
		ROIxWave [2] = Nan
		ROIxWave [3,4] = roi_right
		ROIyWave [0] = bottomMost
		ROIyWave [1] = topMost
		ROIyWave [2] = Nan
		ROIYWave [3] = bottomMost
		ROIyWave [4] = topMost
	else
		NumFrames = numberbykey ("NumFrames", ScanNote, "=", "\r")
		Note RoiXWave, "WaveType:ROIsquare;" + "Red:" + num2str (red) + ";Green:" + num2str (green) + ";Blue:" + num2str (blue) + ";"
		ROIxWave [0,1] = roi_left
		ROIxWave [2,3] = roi_right
		ROIxWave [4] = roi_left
		ROIyWave [0] = roi_bottom
		ROIyWave [1,2] = roi_top
		ROIYWave [3,4] = roi_bottom
	endif
	// add ROI to list of ROIS 
	WAVE/t RoiListWave = root:Packages:twoP:examine:RoiListWave
	WAVE RoiListSelWave = root:Packages:twoP:examine:RoiListSelWave
	insertpoints (numpnts (ROIListWave)), 1, RoiListWave, RoiListSelWave
	RoiListWave [numpnts (ROIListWave) -1] = curScan + "_R" + num2str (ROINum)
	// Draw ROI on twoP ScanGraph, if not there already
	doWindow/F twoPScanGraph
	if (V_Flag)	// window is there
		string subWinTraces = TraceNameList(S_marqueeWin, ";", 1)
		if (whichListItem(ROIBaseName + "_y", subWinTraces, ";") == -1)	// trace is not there
			appendtograph/W=$S_marqueeWin/C =(red,green,blue) ROIyWave vs ROIxWave
		endif
	else	// window is not open (maybe user set marquee on a different window)
		twoP_ImGraphNew (curScan)
	endif
	//Find the first free name for the ROIavg and make the ROIavg wave
	string ROIAvgBaseName
	if (cmpStr (chStr, "_RGB") ==0)
		ROIAvgBaseName = "root:twoP_Scans:" + curScan + ":" + curScan + "_R" + num2str (ROINum) + "_ratio"
	else
		ROIAvgBaseName = "root:twoP_Scans:" + curScan + ":" +curScan +  "_R" + num2str (ROINum) + chStr + "avg"
	endif
	if (waveExists ($ROIAvgBaseName))
		For (ii =1; WaveExists($ROIAvgBaseName + num2str (ii)); ii += 1)
		endfor
		make/o/n= (NumFrames)$ROIAvgBaseName + num2str (ii)
		WAVE Roiavg = $ROIAvgBaseName + num2str (ii)
	else
		make/o/n= (NumFrames)$ROIAvgBaseName
		WAVE Roiavg = $ROIAvgBaseName
	endif
	if (scanMode == kTimeSeries)
		setscale/P x 0,(numberbykey ("FrameTime",ScanNote, "=", "\r")),"s", RoiAvg
	elseif (scanMode == kLineScan)
		setscale/P x 0,(numberbykey ("LineTime",ScanNote, "=", "\r")),"s", RoiAvg
	elseif (scanMode == kZseries)
		setscale/P x (numberbykey ("ZPos",ScanNote, "=", "\r")),(numberbykey ("ZstepSize",ScanNote, "=", "\r")),"m", RoiAvg
	endif
	note RoiAvg, "ImWave:" + CurScan + ";ROI:" +stringfromlist (2, ROIBaseName, ":") + ";Red:" + num2str (red) + ";Green:" + num2str (green) + ";Blue:" + num2str (blue) + ";deltafed:0;"
	// do the ROI one of 2^3=8 different ways: Line Scan vs 3D wave, with Dark Subtraction or not, ROI avg vs ROI ratio
	if (scanMode == kLineScan)
		if (isRatio)
			if (getDark)
				twoP_ROIdoLineScanRatio(topWave, bottomWave,  curScan + "_R" + num2str (ROINum), ROIavg, darkRect=darkRect)
			else
				twoP_ROIdoLineScanRatio(topWave, bottomWave,  curScan + "_R" + num2str (ROINum), ROIavg)
			endif
		else
			if (getDark)
				twoP_ROIdoLineScanAvg(chWave,  curScan + "_R" + num2str (ROINum), ROIavg, darkRect=darkRect)
			else
				twoP_ROIdoLineScanAvg(chWave,  curScan + "_R" + num2str (ROINum), ROIavg)
			endif
		endif
		// boxCar averaging?
		if (doBCavg)
			Smooth/B (BCwidth), RoiAvg
		endif
	else // a 3D scan
		if (isRatio)
			if	(getDark)
				twoP_ROIdoSquareRatio(topWave, bottomWave, curScan + "_R" + num2str (ROINum), ROIavg, darkRect=darkRect)
			else
				twoP_ROIdoSquareRatio(topWave, bottomWave, curScan + "_R" + num2str (ROINum), ROIavg)
			endif
		else
			if (getDark)
				twoP_ROIdoSquareAvg(chWave, curScan + "_R" + num2str (ROINum), ROIavg, darkRect=darkRect)
			else
				twoP_ROIdoSquareAvg(chWave, curScan + "_R" + num2str (ROINum), ROIavg)
			endif
		endif
	endif
	// apend roiAvg to TracesGraph
	Dowindow/F twoP_tracesGraph
	if (V_Flag)	// window exists
		RemoveFromGraph/Z /W=twoP_tracesGraph $ROIAvgBaseName + "_y"
		appendtograph /W=twoP_TracesGraph/C=(red, green, blue)/L=ROIL/B=Bottom  ROIavg	
		twoP_TracesGraphShareAxes ()	
		Label ROIL "\\Z12Raw 12 bit A/D"  
		ModifyGraph /W=twoP_TracesGraph freePos(ROIL)={0,bottom}, lblPos(ROIL)=45
		ModifyGraph /W=twoP_TracesGraph btLen (ROIL)=2
		ModifyGraph /W=twoP_TracesGraph stLen (ROIL)=1
		ModifyGraph /W=twoP_TracesGraph ftLen (ROIL)=2
	else
		twoP_TracesGraphNew (curScan)
	endif
end

//******************************************************************************************************
// Processes a Square ROI avg, with optional dark subtraction
// Last Modified 2026/09/13 by Jamie Boyd
Function twoP_ROIdoSquareAvg(chWave, ROI, ROIavg, [darkRect])
	WAVE chWave
	string ROI
	wave ROIavg
	Struct rectf &darkRect
		
	WAVE roix = $"root:twoP_ROIs:" + ROI  + "_x"
	WAVE roiy = $"root:twoP_ROIs:" + ROI  + "_y"
	variable left =roix [0]
	variable right =roix [2]
	variable bottom = roiy[0]
	variable top = roiy [1]
	
	// look at each frame in the scan
	variable ii, numFrames = dimsize (chWave, 2)
	FOR (ii=0; ii < NumFrames; ii += 1)
		imagestats/GS={left, right, bottom, top}/P=(ii) chwave
		RoiAvg [ii] = V_avg
	ENDFOR
	// calculate dark values ?
	if (!(paramisdefault (darkRect)))  // calculate dark value
		variable darkAvg
		for (darkAvg =0, ii=0; ii < NumFrames; ii += 1)
			imagestats/GS={darkRect.left ,darkRect.right, darkRect.bottom, darkRect.top}/P=(ii) chwave
			darkAvg += V_avg
		endfor
		darkAvg /= NumFrames
		RoiAvg -= darkAvg
	endif
end

//******************************************************************************************************
// Processes a Square ROI ratio, with optional dark subtraction
// Last Modified 2026/09/13 by Jamie Boyd
Function twoP_ROIdoSquareRatio(topWave, bottomWave, ROI, ROIratio, [darkRect])
	WAVE topWave, bottomWave
	string ROI
	wave ROIratio
	Struct rectf &darkRect
		
	WAVE roix = $"root:twoP_ROIs:" + ROI  + "_x"
	WAVE roiy = $"root:twoP_ROIs:" + ROI  + "_y"
	variable left = roix [0]
	variable right = roix [2]
	variable top = roiy [1]
	variable bottom = roiy [0]
	// look at each frame in the scan
	variable ii, numFrames = dimsize (topWave, 2), topAvg
	// calculate dark values ?
	variable darkAvgTop, darkAvgBottom
	
	if (!(paramIsDefault(darkRect)))  // calculate dark value
		FOR (darkAvgTop =0, darkAvgBottom=0, ii=0; ii < NumFrames; ii += 1)
			imagestats/GS={darkRect.left ,darkRect.right, darkRect.bottom, darkRect.top}/P=(ii) topWave
			darkAvgTop += V_avg
			imagestats/GS={darkRect.left ,darkRect.right, darkRect.bottom, darkRect.top}/P=(ii) bottomWave
			darkAvgBottom += v_avg
		endfor
		darkAvgTop/=NumFrames
		darkAvgBottom/=NumFrames
	else
		darkAvgTop =0
		darkAvgBottom =0
	endif
	for (ii=0; ii < NumFrames; ii += 1)
		imagestats/GS={left ,right, bottom ,top}/P=(ii) topWave
		topAvg = v_avg
		imagestats/GS={left ,right, bottom ,top}/P=(ii) bottomWave
		ROIratio [ii] = (topAvg - darkAvgTop)/(V_avg - darkAvgBottom)
	endfor
end

//******************************************************************************************************
// Processes a LineScan ROI avg, with optional dark subtraction
// Last Modified Jul 23 2010 by Jamie Boyd
function twoP_ROIdoLineScanAvg(chWave, ROI, ROIavg, [darkRect])
	WAVE chWave
	string ROI
	wave ROIavg
	Struct rectf &darkRect
	
	WAVE roix = $"root:twoP_ROIs:" + ROI  + "_x"
	WAVE roiy = $"root:twoP_ROIs:" + ROI  + "_y"
	string scan = nameofWave (chWave) 
	scan = removeEnding (removeEnding (scan, "_ch1"), "_ch2")
	SVAR scanNote = $"root:twoP_Scans:" + scan + ":" + scan + "_info"
	
	variable startP = (roix [0] - numberbykey ("XPos", scanNote, "=", "\r"))/numberbykey ("XpixSize", scanNote, "=", "\r")
	variable endP = (roix [3] - numberbykey ("XPos", scanNote, "=", "\r"))/numberbykey ("XpixSize", scanNote, "=", "\r")
	variable ii, numLines = dimsize (chWave, 1)
	// look at each line in the lineScan
	for (ii=0; ii < numLines; ii += 1)
		imagetransform/G=(ii) getCol chwave
		WAVE W_ExtractedCol
		wavestats/Q/M=1/R=[startP, endP] W_ExtractedCol
		RoiAvg [ii] = V_avg
	endfor
	if (!(paramisDefault(darkRect))) // calculate dark value
		imagestats/GS={darkRect.left ,darkRect.right, roiy [0] ,roiy [1]} chwave
		ROIAvg -= V_avg
	endif
end

//******************************************************************************************************
// Processes a LineScan ROI ratio, with optional dark subtraction
// Last Modified Jul 23 2010 by Jamie Boyd
function twoP_ROIdoLineScanRatio(topWave, bottomWave, ROI, ROIratio, [darkRect])
	WAVE topWave, bottomWave
	string ROI
	wave ROIratio
	Struct rectf &darkRect
	
	WAVE roix = $"root:twoP_ROIs:" + ROI  + "_x"
	WAVE roiy = $"root:twoP_ROIs:" + ROI  + "_y"
	string scan = nameofWave (topWave) 
	scan = removeEnding (removeEnding (scan, "_ch1"), "_ch2")
	SVAR scanNote = $"root:twoP_Scans:" + scan + ":" + scan + "_info"
	variable startP = (roix [0] - numberbykey ("XPos", scanNote, "=", "\r"))/numberbykey ("XpixSize", scanNote, "=", "\r")
	variable endP = (roix [3] - numberbykey ("XPos", scanNote, "=", "\r"))/numberbykey ("XpixSize", scanNote, "=", "\r")
	// calculate dark values ?
	variable darkAvgTop =0, darkAvgBottom =0
	if (!(paramIsDefault (darkRect)))// calculate dark value
		imagestats/GS={darkRect.left ,darkRect.right, roiy [0] ,roiy [1]} topWave
		darkAvgTop = V_avg
		imagestats/GS={darkRect.left ,darkRect.right, roiy [0] ,roiy [1]} bottomWave
		darkAvgBottom = V_avg
	endif
	// look at each line in the lineScan
	variable ii, numLines = dimsize (topWave, 1), topAVg
	for (ii=0; ii < NumLines; ii += 1)
		imagetransform/G=(ii) getCol topWave
		WAVE W_ExtractedCol
		wavestats/Q/M=1/R=[startP, endP] W_ExtractedCol
		topAvg = V_avg
		imagetransform/G=(ii) getCol bottomWave
		wavestats/Q/M=1/R=[startP, endP] W_ExtractedCol
		ROIratio [ii] = (topAvg - darkAvgTop)/(V_avg - darkAvgBottom)
	endfor	
end



//******************************************************************************************************
// ---------------------------Functions for image histogram ------------------------------------------
//******************************************************************************************************


// **********************************************************************************
// Makes histogram display and/or adjusts channels displayed on histogram graph
// Last Modified: 2025/08/02 by Jamie Boyd
Function twoP_HistMakeGraph()
	
	SVAR curScan = root:packages:twoP:examine:CurScan
	doWindow/F twoP_HistGraph
	if(V_Flag) // window already exists
		DoWindow /T twoP_HistGraph,  curScan + " Histogram"
	else
		display/N=twoP_HistGraph/k=1 as curScan + " Histogram"
		WC_WindowCoordinatesRestore("twoP_HistGraph")
	endif
	SVAR ScanInfo = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	// channels existing for this scan - limit Histograms to these channels, delete if neccesary
	string scanChans = StringByKey("imChanDesc", ScanInfo, "=", "\r")
	// selected channels for histogram
	SVAR selChans = root:packages:twoP:examine:HistGraphSelChans 
	// remove what don't belong
	// make sure selected chans are in scan chans
	variable iChan, nChans = itemsInList(selChans, ",")
	string aChan
	for(iChan =nChans -1; iChan >= 0; iChan -=1)
		aChan = stringFromList(iChan, selChans, ",")
		if(WhichListItem(aChan, scanChans, ",", 0, 0) ==-1)
			selChans = RemoveFromList(aChan, selChans, ",")
		endif
	endfor
	// remove histograms that are not selected
	// Histograms already on the graph 
	string existingHists = guiplistWavesFromGraph("twoP_HistGraph" , "HistWave*", 1, 0, "")
	nChans = itemsInList(existingHists, ";")
	string HistWaveName
	for(iChan =0; iCHan < nChans; iChan +=1)
		HistWaveName = stringFromList(iChan, existingHists, ";")
		sscanf HistWaveName, "HistWave%s", aChan
		if(WhichListItem(aChan, selChans, ",", 0, 0) == -1)
			removefromGraph/W=twoP_HistGraph $HistWaveName, $"ImRangeLefty" + aChan, $"ImRangerighty" + aChan
			existingHists = RemoveFromList(HistWaveName, existingHists, ";", 0)
		endif
	endfor
	// append channels as needed
	string left_yName, right_yName
	nChans = itemsInList(selChans, ",")
	variable axisFrac =(1-.02*(nChans-1))/nChans
	for(iChan =0; iChan < nCHans; iChan +=1)
		aChan = stringFromList(iChan, selChans, ",")
		if(WhichListItem("HistWave" + aChan, existingHists, ";", 0, 0) == -1) // need to append the hist
			WAVE/Z histWave = $"root:Packages:twoP:Examine:HistWave" + aChan // first need to make the hist
			if(!(waveExists(histWave)))
				twoP_LUTmakeChanVars(aChan)
				//WAVE histWave = $"root:Packages:twoP:Examine:HistWave" + aChan
			endif
			twoP_HistAddChannel(aChan)
		endif
		// share axis space
		ModifyGraph/W=twoP_HistGraph axisEnab($"L_" +  aChan)={(iChan * axisFrac) +(iChan * .01) ,((iChan + 1) * axisFrac) +(iChan * .01)}
	endfor
	if(!(V_Flag))
		label bottom "Raw A/D Value"
		controlbar 22
		CheckBox LinearCheck,pos={4,2},size={53,16},proc=twoP_HistAxisCheckProc,title="Linear"
		CheckBox LinearCheck,fSize=12,value= 1,mode=1
		CheckBox LogCheck,pos={67,2},size={40,16},proc=twoP_HistAxisCheckProc,title="Log"
		CheckBox LogCheck,fSize=12,value= 0,mode=1
	endif
	ModifyGraph margin(left)=35
	// save/apply window position
	SetWindow twoP_HistGraph hook(infoHook)= twoP_UtilSaveWinPosHook, hookevents = 2
	WC_WindowCoordinatesRestore("twoP_HistGraph")
	
end


// **********************************************************************************
// adds a channel to be displayed on histogram display
// Last Modified: 2025/08/02 by Jamie Boyd
Function twoP_HistAddChannel(aChan)
	string aChan
	doWindow/F twoP_HistGraph
	if(!(V_Flag)) // window already exists
		return 1
	endif
	string HistWaveName = "HistWave" + aChan
	WAVE histWave = $"root:Packages:twoP:Examine:" + HistWaveName
	WAVE left_y = $"root:Packages:twoP:examine:ImRangeLefty" + aChan
	string left_yName = "ImRangeLefty" + aChan
	WAVE left_x = $"root:Packages:twoP:examine:ImRangeLeftx" + aChan
	WAVE right_y = $"root:Packages:twoP:examine:ImRangerighty" + aChan
	string right_yName = "ImRangerighty" + aChan
	WAVE right_x = $"root:Packages:twoP:examine:ImRangerightx" + aChan
	NVAR ChFirst = $"root:Packages:twoP:examine:" + aChan + "FirstLUTColor"
	NVAR ChLast = $"root:Packages:twoP:examine:" + aChan + "LastLUTColor"
	left_x = ChFirst
	right_x = ChLast
	appendtograph/W=twoP_HistGraph/L= $"L_" + aChan histWave
	modifygraph/W=twoP_HistGraph rgb($HistWaveName) =(0,0,0), mode($HistWaveName) =1
	appendtograph/W=twoP_HistGraph/L= $"L_" + aChan left_y vs left_x
	modifygraph/W=twoP_HistGraph rgb($left_yName) =(0,0,65535), lsize($left_yName)=2
	appendtograph/W=twoP_HistGraph/L= $"L_" + aChan right_y vs right_x
	modifygraph/W=twoP_HistGraph rgb($right_yName) =(65535,0,0), lsize($right_yName)=2
	ModifyGraph freePos($"L_" + aChan)={0,bottom}
	label $"L_" + aChan  aChan +  " Number"
	ModifyGraph lblPos($"L_" + aChan)= 55
	return 0
end



//****************************************************************************************************
// Lists channels for histogram, marking with checkmarks ones already displayed
// Last Modified: 2025/08/01 by Jamie Boyd
function/S twoP_HistGraphListChans()
	SVAR curScan = root:packages:twoP:examine:curScan
	SVAR/Z scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	if(SVAR_EXISTS(scanStr))
		string chanList = StringByKey("imChanDesc", scanStr, "=", "\r")
		SVAR selChans = root:packages:twoP:examine:HistGraphSelChans
		variable iChan, nChans = itemsInList(chanList, ",")
		string aChan, outList = ""
		for(iChan =0; iChan < nChans; iChan += 1)
			aChan = stringfromlist(iChan, chanList, ",")
				if(FindListItem(aChan, selChans, ",") > -1)
					outList += "\\M1!"  +num2char(18)
				endif
				outList += aChan + ";"
		endfor
		return outList
	else
		return ""
	endif
end


// ***********************************************************************************
// adds or removes histogram for selected channel
// Last Modified: 2025/08/01 by Jamie Boyd
Function twoP_HistGraphChansPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR selChans = root:packages:twoP:examine:HistGraphSelChans
			if(FindListItem(pa.popStr, selChans, ",") > -1)  // removing a channel
				selChans = sortList(removeFromList(pa.popStr, selChans, ","), ",")
				doWindow/F twoP_HistGraph
				if(V_Flag) // window was found
					string histName = "HistWave" + pa.popStr
					string leftName = "ImRangeLefty" + pa.popStr
					string rightName = "ImRangerighty" + pa.popStr
					removefromGraph/W=twoP_HistGraph $histName, $leftName, $rightName
					twoP_TraceShareYAxisSpace("twoP_HistGraph")
				endif
			else
				selChans = sortList(addlistItem(pa.popStr, selChans, ","), ",") // adding a channel
				doWindow/F twoP_HistGraph
				// do the histogram
				twoP_HistDoChannel(pa.popStr)
				if(V_Flag) // window was found
					twoP_HistAddChannel(pa.popStr)
					twoP_TraceShareYAxisSpace("twoP_HistGraph")
				endif
			endif
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End


// *************************************************************************
// Does a histogram of the selected channel for the current scan
// Last Modified 2025/08/02 by Jamie Boyd
Function twoP_HistDoChannel(aChan)
	string aChan
	SVAR curScan = root:packages:twoP:examine:curScan
	SVAR scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	variable mode = NumberByKey("mode", scanStr, "=", "\r") 
	variable doframe 	// set to do a single frame from a stack, else doing whole wave
	if((mode == kLineScan) ||(mode == kSingleImage) ||(mode == kLiveMode)) 
		doFrame = 0
	else
		controlinfo/w= twoP_Controls HistFrameCheck
		doFrame = V_Value
	endif
	// make sure hist wave exists
	WAVE/Z HistWave = $"root:Packages:twoP:Examine:HistWave" + aChan
	if(!(WaveExists(HistWave)))
		twoP_LUTmakeChanVars(aChan)
		WAVE HistWave = $"root:Packages:twoP:Examine:HistWave" + aChan
	endif
	if(doFrame)
		WAVE chWave = $"root:packages:twoP:examine:scanGraph_" + aChan
		WAVE scanwave =$"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
		NVAR curVal = root:packages:twoP:examine:curFramePos
		ProjectZSlice(scanwave, chWave, curval)
	else // whole stack
		WAVE chWave =$"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
	endif
	Histogram /B=2 chWave, HistWave
End


//********************************************************************************************
// Buton procedure makes a histogram for selected channels of the current scan and disaplys them
// Last Modified Jul 14 2010  by Jamie Boyd
Function twoP_HistButtonProc(ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			SVAR selChans = root:packages:twoP:examine:HistGraphSelChans
			variable iChan, nChans = itemsInList(selChans, ",")
			string aChan
			for(ichan =0;iChan < nChans ; iChan +=1)
				aChan = stringFromList(iChan, selChans, ",")
				twoP_HistDoChannel(aChan)
			endfor
			twoP_HistMakeGraph()
			break
	endswitch
	return 0
End

//********************************************************************************************
// Unchecks other radio button and calls histogram button procedure when checked
// last modified 2025/08/02 by Jamie Boyd
Function twoP_HistTypeCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			Variable checked = cba.checked
			if(cmpStr(cba.ctrlname, "HistFrameCheck") == 0)
				checkbox HistStackCheck, win = twoP_Controls, value = 0
			else
				checkbox HistFrameCheck, win = twoP_Controls, value = 0
			endif
			STRUCT WMButtonAction ba
			ba.eventCode = 2
			twoP_HistButtonProc(ba)
			break
	endswitch
	return 0
End

//********************************************************************************************
// CheckBox on histGraph sets left axes to log scaling when checked, linear scaling when un-checked
Function twoP_HistAxisCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			variable isLog
			if(cmpStr(cba.ctrlName, "LinearCheck") == 0)
				checkbox LogCheck value = 0
				isLog =0
			else
				checkbox LinearCheck value = 0
				isLog =1
			endif
			string axesStr = ListMatch(axislist("twoP_HistGraph"), "L_*" , ";"), anAxis
			variable iAxis, nAxes = itemsinlist(axesStr, ";")
			for(iAxis =0; iAxis < nAxes; iAxis +=1)
				anAxis = stringFromList(iAxis, axesStr, ";")
				ModifyGraph log($anAxis) = isLog
			endfor
			break
	endswitch
	return 0
End


//******************************************************************************************************
// Edit this function to call user-supplied analysis code
// Last midified 2025/09/19 by Jamie Boyd
Function MakeMiscPanel(ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			doalert 0, "This button exists so you can call your own special-purpose code from it by editing the \"MakeMiscPanel\" function."
			break
		case -1: // control being killed
			break
	endswitch

	return 0
End


// ***********************************************************************************************************************************
// ----------------------------ScanGraph Image LUT Controls on a per channel basis -----------------------------------------------
// ***********************************************************************************************************************************

//*******************************************************************************************
// Creates global variables for LUT control adjustments. Runs when a procedure can't find globals for a channel
//last modified 2025/07/25 by Jamie Boyd
function twoP_LUTmakeChanVars(LUTchan)
	string LUTchan // name of image channel we are working with
	
	Variable/G $"root:packages:twoP:Examine:" + LUTchan + "LUTAuto" =0
	Variable/G $"root:packages:twoP:Examine:" + LUTchan + "LUTto96" =0
	Variable/G $"root:Packages:twoP:examine:" + LUTChan + "CTable" = 1									// default grey scale
	String/G $"root:Packages:twoP:examine:" + LUTchan + "CTableStr"="Grays"								// name of color table, popmenu proc wants the name
	Variable/G $"root:Packages:twoP:examine:" + LUTchan + "LUTInvert" = 0 								// don't invert the LUT
	Variable/G $"root:Packages:twoP:examine:" + LUTchan + "FirstLUTColor" = 0							// First color for LUT
	Variable/G $"root:Packages:twoP:examine:" + LUTchan + "LastLUTColor" =(2^kTwoPimageBits)-1		// last color for LUT e.g., 4095 for 12 bit images
	Variable/G $"root:Packages:twoP:examine:" + LUTchan + "BeforeMode" = 1 								// 0 means first color, 1 means selected color, 2 means transparent
	String/G $"root:Packages:twoP:examine:" + LUTchan + "BeforeColors" = "0,0,65535" 					// use blue for image values before  first color with before mode 1
	Variable/G $"root:Packages:twoP:examine:" + LUTchan + "AfterMode" = 1 								// 0 means last color, 1 means selected color, 2 means transparent
	String/G $"root:Packages:twoP:examine:" + LUTchan + "AfterColors" = "65535,0,0" 					// use red for image values greater tan lest color, with after mode 1
	// make waves to display LUT on histogram
	make/o $"root:Packages:twoP:examine:ImRangeLeftx" + LUTchan = {(0.05 * 2^kTwoPimageBits),(0.05 * 2^kTwoPimageBits)}
	make/o $"root:Packages:twoP:examine:ImRangeLefty" + LUTchan = {0.1,inf}
	make/o $"root:Packages:twoP:examine:ImRangeRightx" + LutChan = {(0.95 * 2^kTwoPimageBits) ,(0.95 * 2^kTwoPimageBits)}
	make/o $"root:Packages:twoP:examine:ImRangeRighty" + LutChan = {0.1,inf}
	// make histogram wave as well
	make/o/n =(2^kTwoPimageBits) $"root:Packages:twoP:Examine:HistWave" + LUTchan
	WAVE HistWave = $"root:Packages:twoP:Examine:HistWave" + LUTchan
	setscale/p x, 0, 1	, "", HistWave
end

//********************************************************************************************
// Applies LUT settings from all the LUT controls to a channel image in the scan graph
// Last Modified: 2025/07/25 by Jamie Boyd
function twoP_LUTApplysettings(LUTchan)
	string LUTchan  //not limited to ch1 or ch2 anymore
	SVAR curScan = root:packages:twoP:examine:curScan
	SVAR ScanStr = $"root:twoP_Scans:" + CurScan + ":" + CurScan + "_info"
	variable scanMode = numberbykey("mode", curScan, "=", "\r" )
	Switch(scanMode)
		case kLiveMode:
		case kZSeries:
		case kTimeSeries:
			wave scangraphWave = $"root:Packages:twoP:examine:scanGraph_" + LUTchan
			break
			// 2D waves displayed directly in the graph
		case kLineScan:
		case kSingleImage:
			wave scangraphWave =$"root:twoP_Scans:" + curScan + ":" + curScan + LUTchan
			break
	endSwitch
	// Reference needed LUT globals for this channel - make sure they exist
	SVAR/Z CTableStr = $"root:Packages:twoP:examine:" + LUTchan + "CTableStr"
	NVAR/Z inVert =$"root:Packages:twoP:examine:" + LUTchan + "LUTInvert"
	NVAR/Z FirstLUTColor = $"root:Packages:twoP:examine:" + LUTchan + "FirstLUTColor"
	NVAR/Z LastLutColor = $"root:Packages:twoP:examine:" + LUTchan + "LastLUTColor"
	NVAR/Z autoLUT = $"root:packages:twoP:Examine:" + LUTchan + "LUTAuto"
	NVAR/Z beforeMode = $"root:Packages:twoP:examine:" + LutChan + "BeforeMode"
	SVAR/Z beforeColors = $"root:Packages:twoP:examine:" + LUTchan + "BeforeColors"
	NVAR/Z afterMode =  $"root:Packages:twoP:examine:" + LUTchan + "AfterMode"
	SVAR/Z afterColors = $"root:Packages:twoP:examine:" + LUTchan + "AfterColors"
	if(!(SVAR_Exists(CTableStr) && NVAR_Exists(invert) && NVAR_Exists(FirstLUTColor) && \
		NVAR_Exists(LastLUTColor) && 	 NVAR_Exists(autoLut) && NVAR_Exists(beforeMode) && \
		  SVAR_Exists(beforeCOlors)  && NVAR_Exists(afterMode) && SVAR_Exists(afterCOlors)))
		twoP_LUTmakeChanVars(LUTchan)
		SVAR CTableStr = $"root:Packages:twoP:examine:" + LUTchan + "CTableStr"
		NVAR inVert =$"root:Packages:twoP:examine:" + LUTchan + "LUTInvert"
		NVAR FirstLUTColor = $"root:Packages:twoP:examine:" + LUTchan + "FirstLUTColor"
		NVAR LastLutColor = $"root:Packages:twoP:examine:" + LUTchan + "LastLUTColor"
		NVAR autoLUT = $"root:packages:twoP:Examine:" + LUTchan + "LUTAuto"
		NVAR beforeMode = $"root:Packages:twoP:examine:" + LutChan + "BeforeMode"
		SVAR beforeColors = $"root:Packages:twoP:examine:" + LUTchan + "BeforeColors"
		NVAR afterMode =  $"root:Packages:twoP:examine:" + LUTchan + "AfterMode"
		SVAR afterColors = $"root:Packages:twoP:examine:" + LUTchan + "AfterColors"
	endif
	// subwindow on scangraph named for channel
	string subWinStr  = "twoPscanGraph#G" + LUTchan
	variable rColor, gColor, bColor
	if(autoLUT)
		ModifyImage/w=$subWinStr $nameofwave(scangraphWave) ctab= {*,*,$CTableStr,inVert}
	else
		ModifyImage/w=$subWinStr $nameofwave(scangraphWave) ctab= {FirstLUTColor,LastLutColor,$CTableStr,inVert}
		switch(beforeMode) // 0 means first color, 1 means selected color, 2 means transparent
			case 0: // Use first color
				ModifyImage/w=$subWinStr $nameofwave(scangraphWave), minRGB = 0
				break
			case 1: // Use selected color
				rColor = str2num(stringFromlist(0, beforeColors, ","))
				gColor = str2num(stringFromlist(1, beforeColors, ","))
				bColor = str2num(stringFromlist(2, beforeColors, ","))
				ModifyImage/w=$subWinStr $nameofwave(scangraphWave), minRGB =(rColor, gColor, bColor)
				break
			case 2: // transparent
				ModifyImage/w=$subWinStr $nameofwave(scangraphWave), minRGB = NaN
		endswitch
		
		switch(afterMode) // 0 means last color, 1 means selected color, 2 means transparent
			case 0: // Use last color
				ModifyImage/w=$subWinStr $nameofwave(scangraphWave), maxRGB = 0
				break
			case 1: // Use selected color
				rColor = str2num(stringFromlist(0, afterColors, ","))
				gColor = str2num(stringFromlist(1, afterColors, ","))
				bColor = str2num(stringFromlist(2, afterColors, ","))
				ModifyImage/w=$subWinStr $nameofwave(scangraphWave), maxRGB =(rColor, gColor, bColor)
				break
			case 2: // transparent
				ModifyImage/w=$subWinStr $nameofwave(scangraphWave), maxRGB = NaN
		endswitch
	endif
end

//********************************************************************************************
// After choosing a channel to apply LUT  to, adjusts all the controls for LUT to the ones for that channel
// Last Modified: 2025/08/07 by Jamie Boyd
Function twoP_LUTchanPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			// set currently selected channel
			SVAR LUTchan = root:Packages:twoP:examine:LUTChan
			LUTChan = pa.popStr
			// Reference needed LUT globals for this channel - make sure hey exist
			NVAR/Z CTable =  $"root:Packages:twoP:examine:" + LUTchan + "CTable"
			SVAR/Z CTableStr = $"root:Packages:twoP:examine:" + LUTchan + "CTableStr"
			NVAR/Z inVert =$"root:Packages:twoP:examine:" + LUTchan + "LUTInvert"
			NVAR/Z FirstLUTColor = $"root:Packages:twoP:examine:" + LUTchan + "FirstLUTColor"
			NVAR/Z LastLutColor = $"root:Packages:twoP:examine:" + LUTchan + "LastLUTColor"
			NVAR/Z autoLUT = $"root:packages:twoP:Examine:" + LUTchan + "LUTAuto"
			NVAR/Z beforeMode = $"root:Packages:twoP:examine:" + LutChan + "BeforeMode"
			SVAR/Z beforeColors = $"root:Packages:twoP:examine:" + LUTchan + "BeforeColors"
			NVAR/Z afterMode =  $"root:Packages:twoP:examine:" + LUTchan + "AfterMode"
			SVAR/Z afterColors = $"root:Packages:twoP:examine:" + LUTchan + "AfterColors"
			NVAR/Z LUTto96 =  $"root:Packages:twoP:examine:" + LUTchan + "LUTto96"
			if(!(NVAR_Exists(CTable) && SVAR_Exists(CTableStr) && NVAR_Exists(invert) && NVAR_Exists(FirstLUTColor) && \
				NVAR_Exists(LastLUTColor) && 	 NVAR_Exists(autoLut) && NVAR_Exists(beforeMode) && \
				  SVAR_Exists(beforeCOlors)  && NVAR_Exists(afterMode) && SVAR_Exists(afterCOlors)))
				twoP_LUTmakeChanVars(LUTchan)
				NVAR CTable =  $"root:Packages:twoP:examine:" + LUTchan + "CTable"
				SVAR CTableStr = $"root:Packages:twoP:examine:" + LUTchan + "CTableStr"
				NVAR inVert =$"root:Packages:twoP:examine:" + LUTchan + "LUTInvert"
				NVAR FirstLUTColor = $"root:Packages:twoP:examine:" + LUTchan + "FirstLUTColor"
				NVAR LastLutColor = $"root:Packages:twoP:examine:" + LUTchan + "LastLUTColor"
				NVAR autoLUT = $"root:packages:twoP:Examine:" + LUTchan + "LUTAuto"
				NVAR beforeMode = $"root:Packages:twoP:examine:" + LutChan + "BeforeMode"
				SVAR beforeColors = $"root:Packages:twoP:examine:" + LUTchan + "BeforeColors"
				NVAR afterMode =  $"root:Packages:twoP:examine:" + LUTchan + "AfterMode"
				SVAR afterColors = $"root:Packages:twoP:examine:" + LUTchan + "AfterColors"
				NVAR LUTto96 =  $"root:Packages:twoP:examine:" + LUTchan + "LUTto96"
			endif
			
			variable hasScanGraph =0
			if(cmpStr("twoPscanGraph",WinList("twoPscanGraph", "", "" )) == 0)
				hasScanGraph =1
			endif
			variable rColor, gColor, bColor
			// adjust LUT popmenu
			popupmenu LUTpopUp win=twoP_Controls, mode = CTable
			// Adjust invert check
			checkbox LUTInvertCheck win=twoP_Controls, variable =inVert
			// adjust First and Last color SetVariables
			setvariable LUTFirstValueSetVar win=twoP_Controls, variable = FirstLUTColor
			setvariable LUTLastValueSetVar win=twoP_Controls, variable = LastLutColor
			// Adjust MinMax slider
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kLeftThumb, FirstLUTColor,skipUpdate=1)
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kRightThumb, LastLutColor,skipUpdate=1)
			// Adjust LUT autoCheck
			checkbox LUTautoCheck win=twoP_Controls, variable = $"root:packages:twoP:examine:" + LUTChan + "LUTauto"
			checkbox LUT96check win=twoP_Controls, variable = $"root:packages:twoP:examine:" + LUTChan + "LUTto96"
			if(hasScanGraph)
				setvariable LUTFirstValueSetVar win=twoPscanGraph#controlPanel, variable = FirstLUTColor
				setvariable LUTLastValueSetVar win=twoPscanGraph#controlPanel, variable = LastLutColor
				MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kLeftThumb, FirstLUTColor,skipUpdate=1)
				MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kRightThumb, LastLutColor,skipUpdate=1)
				checkbox LUT96check  win=twoPscanGraph#controlPanel, variable = $"root:packages:twoP:examine:" + LUTChan + "LUTto96"
			endif

			// Adjust first color radio buttons and popmenu
			switch(beforeMode) // 0 means first color, 1 means selected color, 2 means transparent
				case 0: // Use first color
					checkbox LUTBeforeUseFirstCheck win=twoP_Controls, value = 1
					checkbox LUTBeforeUseColorCheck win=twoP_Controls, value = 0
					checkBox LUTBeforeUseTransCheck  win=twoP_Controls, value = 0
					break
				case 1: // Use selected color
					checkbox LUTBeforeUseFirstCheck win=twoP_Controls, value = 0
					checkbox LUTBeforeUseColorCheck win=twoP_Controls, value = 1
					checkBox LUTBeforeUseTransCheck  win=twoP_Controls, value = 0
					rColor = str2num(stringFromlist(0, beforeColors, ","))
					gColor = str2num(stringFromlist(1, beforeColors, ","))
					bColor = str2num(stringFromlist(2, beforeColors, ","))
					popupmenu LUTBeforeColorPopUp win=twoP_Controls, popcolor =(rColor,gColor,bColor)
					break
				case 2: // Use transparent
					checkbox LUTBeforeUseFirstCheck win=twoP_Controls, value = 0
					checkbox LUTBeforeUseColorCheck win=twoP_Controls, value = 0
					checkBox LUTBeforeUseTransCheck  win=twoP_Controls, value = 1
					break
			endSwitch
				// Adjust Last color radio buttons and popmenu
				switch(afterMode) // 0 means last color, 1 means selected color, 2 means transparent
					case 0: // Use last color
						checkbox LUTAfterUseLastCheck win=twoP_Controls, value = 1
						checkbox LUTAfterUseColorCheck win=twoP_Controls, value = 0
						checkBox LUTAfterUseTransCheck  win=twoP_Controls, value = 0
						break
					case 1: // Use selected color
						checkbox LUTAfterUseLastCheck win=twoP_Controls, value = 0
						checkbox LUTAfterUseColorCheck win=twoP_Controls, value = 1
						checkBox LUTAfterUseTransCheck  win=twoP_Controls, value = 0
						rColor = str2num(stringFromlist(0, afterColors, ","))
						gColor = str2num(stringFromlist(1, afterColors, ","))
						bColor = str2num(stringFromlist(2, afterColors, ","))
						popupmenu LUTAfterColorPopUp win=twoP_Controls, popcolor =(rColor,gColor,bColor)
						break
					case 2: // Use transparent
						checkbox LUTAfterUseLastCheck win=twoP_Controls, value = 0
						checkbox LUTAfterUseColorCheck win=twoP_Controls, value = 0
						checkBox LUTAfterUseTransCheck  win=twoP_Controls, value = 1
						break
				endswitch
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End


//******************************************************************************************************
// Function for the LUT popup menu. Select a look up table to use for selected channel of the scan and save info in global variables for the channel
// Last Modified 2025/07/25 by Jamie Boyd
Function twoP_LUTPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR LUTChan = root:Packages:twoP:examine:LUTChan
			// save changed value in appropriate global for selected channel
			NVAR/z CTable = $"root:Packages:twoP:examine:" + LUTchan + "CTable"
			SVAR/z ctableStr = $"root:Packages:twoP:examine:" + LUTchan + "CTableStr"
			if(!(NVAR_Exists(CTable) && SVAR_Exists(cTableStr)))
				 twoP_LUTmakeChanVars(LUTchan)
				NVAR CTable = $"root:Packages:twoP:examine:" + LUTchan + "CTable"
				SVAR ctableStr = $"root:Packages:twoP:examine:" + LUTchan + "CTableStr"
			endif
			CTable = pa.popNum
			cTableStr = pa.popStr
			// Apply Image settings for channel
			if(WhichListItem("G" + LUTChan, childwindowlist("twoPscanGraph"), ";",0, 0) > -1)
				twoP_LUTApplysettings(LUTChan)
			endif
			break
	endswitch
	return 0
End


//******************************************************************************************************
// Function for the LUTinvert Check.
// Last Modified 2025/07/23 by Jamie Boyd
Function twoP_LUTInvertCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			//Update image settings for selected channel. checkbox is already hooked up to correct variable for channel
			SVAR LUTChan = root:Packages:twoP:examine:LUTChan
			if(WhichListItem("G" + LUTchan, childwindowlist("twoPscanGraph"), ";", 0, 0) > -1)
				twoP_LUTApplysettings(LUTChan)
			endif		
			break
	endswitch
	return 0
End

			
//******************************************************************************************************
// Function for the LUT first and last values Setvariables.Calls Apply Image settings procedure for selected channel
// Last Modified 2025/07/25 by Jamie Boyd
Function twoP_LUTValsSetVarProc(sva) : SetVariableControl
	STRUCT WMSetVariableAction &sva

	switch( sva.eventCode )
		case 1: // mouse up
		case 2: // Enter key
		case 3: // Live update
			SVAR LUTchan = root:Packages:twoP:examine:LUTChan 
			// check for global variable for this chan
			NVAR/Z FirstColor = $"root:packages:twoP:examine:" + LUTchan + "FirstLutColor"
			NVAR/Z LastColor = $"root:packages:twoP:examine:" + LUTchan + "LastLutColor"
			WAVE/Z leftWave = $"root:Packages:twoP:examine:ImRangeLeftx" + LUTchan
			WAVE/Z rightWave = $"root:Packages:twoP:examine:ImRangerightx" + LUTchan
			if(!(NVAR_Exists(FirstColor) && NVAR_Exists(LastCOlor) && WAVEExists(LeftWave) && WaveExists(rightWave)))
				twoP_LUTmakeChanVars(LUTchan)
				NVAR FirstColor = $"root:packages:twoP:examine:" + LUTchan + "FirstLutColor"
				NVAR LastColor = $"root:packages:twoP:examine:" + LUTchan + "LastLutColor"
				WAVE leftWave = $"root:Packages:twoP:examine:ImRangeLeftx" + LUTchan
				WAVE rightWave = $"root:Packages:twoP:examine:ImRangerightx" + LUTchan
			endif
			
			if(cmpstr(sva.ctrlname, "LUTFirstValueSetVar") == 0)
				if(sva.dval > LastColor)
					FirstColor = LastColor -1
				endif
				leftWave = FirstColor
			else
				if(sva.dval <  firstColor)
					LastColor = FirstColor + 1
				endif
				rightWave = LastColor
			endif
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kLeftThumb, FirstColor, skipUpdate =1)
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kRightThumb, LastColor, skipUpdate =1)
			MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kLeftThumb, FirstColor,skipUpdate =1)
			MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kRightThumb, LastColor,skipUpdate =1)
			// apply image settings
			string SubWinList = childwindowlist("twoPscanGraph")
			if(WhichListItem("G"+LUTchan, SubWinList, ";", 0,0) > -1)
				twoP_LUTApplysettings(LUTchan)
			endif
			break
	endswitch
	return 0
End


//******************************************************************************************************
// Function for the LUT first and last values Sliders.Calls Apply Image settings procedure for selected channel
// Last Modified 2026/07/26 by Jamie Boyd
Function twoP_LUTSliderAction(ctrlName, leftThumb, rightThumb, event, thumb, eventMod)
	string ctrlName			// name of the slider control that called this function
	variable leftThumb		// value left thumb is pointing to
	variable rightThumb	// value right thumb is pointing to
	variable event			// type of event(thumb up or thumb moved
	variable thumb			// 1 if a left thumb was just moved or 2 for a right thumb
	variable eventMod		// from s.eventMod, bit 1 for shift and bit 2 for option key pressed are most useful

	rightThumb = round(rightThumb)
	leftThumb = round(leftThumb)
	//check which channel to modify
	SVAR LUTchan = root:Packages:twoP:examine:LUTChan
	NVAR/Z FirstColor = $"root:packages:twoP:examine:" + LUTchan + "FirstLutColor"
	WAVE/Z leftWave = $"root:Packages:twoP:examine:ImRangeLeftx" + LUTchan
	NVAR/Z LastColor = $"root:packages:twoP:examine:" + LUTchan + "LastLutColor"
	WAVE/Z rightWave = $"root:Packages:twoP:examine:ImRangerightx" + LUTchan
	if(!(NVAR_Exists(FirstColor) && WAVEExists(LeftWave) && NVAR_Exists(LastColor) && WAVEExists(rightWave)))
		twoP_LUTmakeChanVars(LUTchan)
		NVAR FirstColor = $"root:packages:twoP:examine:" + LUTchan + "FirstLutColor"
		WAVE leftWave = $"root:Packages:twoP:examine:ImRangeLeftx" + LUTchan
		NVAR LastColor = $"root:packages:twoP:examine:" + LUTchan + "LastLutColor"
		WAVE rightWave = $"root:Packages:twoP:examine:ImRangerightx" + LUTchan
	endif
	if(thumb & kleftThumb)
		FirstColor = leftThumb
		leftWave = leftThumb
	endif
	if (thumb & kRightThumb)
		LastColor = rightThumb
		rightWave = rightThumb
	endif
	if(event == kCallMouseMoved)
		// Apply image settings
		if(WhichListItem("G" + LUTchan, childwindowlist("twoPscanGraph"), ";", 0, 0) > -1)
			twoP_LUTApplysettings(LUTChan)
		endif
	endif
	//RGB 
	variable toDo = 0
	WAVE rgbFirstLasts = root:packages:twoP:examine:rgbfirstLasts
	SVAR redChan = root:packages:twoP:examine:RGB_RedChan 
	SVAR greenChan = root:packages:twoP:examine:RGB_GreenChan
	SVAR blueChan = root:packages:twoP:examine:RGB_BlueChan
	NVAR RGB_hasRGB = root:packages:twoP:examine:RGB_hasRGB
	if (cmpStr (LUTchan, redChan) ==0)
		if (thumb == kLeftThumb)
			rgbFirstLasts [%firstRed] = leftThumb
		else
			rgbFirstLasts [%lastRed] = rightThumb
		endif
		toDo += 1
	endif
	if (cmpStr (LUTchan, greenChan) ==0)
		if (thumb == kLeftThumb)
			rgbFirstLasts [%firstGreen] = leftThumb
		else
			rgbFirstLasts [%lastGreen] = rightThumb
		endif
		toDo += 2
	endif
	if (cmpStr (LUTchan, blueChan) ==0)
		if (thumb == kLeftThumb)
			rgbFirstLasts [%firstBlue] = leftThumb
		else
			rgbFirstLasts [%lastBlue] = rightThumb
		endif
		toDo += 4
	endif
	if ((RGB_hasRGB) && toDo)
		NVAR gThreadGroupID = root:packages:twoP:examine:rgbThreadGroupID
		newdatafolder/o :tdata
		variable/G :tdata:toDoG = 7
		ThreadGroupPutDF gThreadGroupID, :tdata
	endif
	
	// LUT slider control is duplicated on man control panel and scanGraph control panel, call control on other WITHOUT updating it
	if ((cmpStr (ctrlName, "CPLutslider") == 0) && (cmpstr (winlist ("twoPscanGraph", "","WIN:1"), "")))
		if (thumb & kleftThumb)
			MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kleftThumb, leftThumb, skipUpdate =1)
		endif
		if (thumb & kRightThumb)
			MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kRightThumb, rightThumb, skipUpdate =1)
		endif
	endif
	
	
	if (cmpStr (ctrlName, "SGLutslider") == 0)
		if (thumb & kleftThumb)
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kleftThumb, leftThumb, skipUpdate =1)
		endif
		if (thumb & kRIghtThumb)
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kRightThumb, rightThumb,  skipUpdate =1)
		endif
	endif
	
	
	return 0
End


//******************************************************************************************************
// Sets first and last colors to Min/Max of data, then calls Apply Image settings procedure for selected channel
// Last Modified:
//  2025/07/22 by Jamie Boyd - new channel selction mode
Function twoP_LUTtoDataProc(ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			SVAR LUTChan = root:Packages:twoP:examine:LUTChan
			NVAR/Z FirstColor = $"root:packages:twoP:examine:" + LUTchan + "FirstLutColor"
			WAVE/Z leftWave = $"root:Packages:twoP:examine:ImRangeLeftx" + LUTchan
			NVAR/Z LastColor = $"root:packages:twoP:examine:" + LUTchan + "LastLutColor"
			WAVE/Z rightWave = $"root:Packages:twoP:examine:ImRangerightx" + LUTchan
			if(!(NVAR_Exists(firstColor) && NVAR_Exists(LastColor) && WAVEExists(leftWave) && WAVEExists(rightWave)))
				twoP_LUTmakeChanVars(LUTchan)
				NVAR FirstColor = $"root:packages:twoP:examine:" + LUTchan + "FirstLutColor"
				WAVE leftWave = $"root:Packages:twoP:examine:ImRangeLeftx" + LUTchan
				NVAR LastColor = $"root:packages:twoP:examine:" + LUTchan + "LastLutColor"
				WAVE rightWave = $"root:Packages:twoP:examine:ImRangerightx" + LUTchan
			endif
			
			SVAR curScan = root:packages:twoP:examine:curScan
			SVAR ScanStr = $"root:twoP_Scans:" + CurScan + ":" + CurScan + "_info"
			WAVE scanWave =$"root:twoP_Scans:" + curScan + ":" + curScan + "_" +  LUTChan
			// check for limiting to 96% - we need a full histogram, else just max and min
			NVAR LutTo96 =  $"root:packages:twoP:examine:" + LUTchan + "LUTto96"
			if(LutTo96)
				make/I/U/n=((2^kTwoPimageBits)-1)/FREE histWave
				setscale x 0, ((2^kTwoPimageBits)-1), "", histWave
				histogram/B=2 scanWave, histWave
				variable theSum =  sum(histWave)
				variable ii, runningSum, val2 = theSum * 0.02, val98 = theSum * 0.98
				for(ii =0, runningSum = 0; runningSum < val2; ii += 1, runningSum += histWave [ii])
				endfor
				FirstColor = max (1, round(pnt2x(histWave, ii)))
				for(ii =((2^kTwoPimageBits)-1), runningSum = theSum;  runningSum >val98 ; ii -= 1, runningSum -= histWave [ii])
				endfor
				LastColor = round(pnt2x(histWave, ii))
			else //NOt 96%,just min and max
				WaveStats/M=1/Q scanWave
				FirstColor = max (1,V_min)
				LastColor = V_max
			endif
			// apply first color and last color to dragger waves
			leftWave = FirstColor
			rightWave = LastColor
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kLeftThumb,  FirstColor,skipUpdate=1)
			MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kLeftThumb, FirstColor,skipUpdate=1)
			MinMaxSlider_Manual("twoP_Controls", "CPLUTslider", kRightThumb, LastColor,skipUpdate=1)
			MinMaxSlider_Manual("twoPscanGraph#controlPanel", "SGLUTslider", kRightThumb, LastColor,skipUpdate=1)
			// Apply image settings
			if(WhichListItem("G" + LUTChan, childwindowlist("twoPscanGraph"), ";", 0,0) > -1)
				twoP_LUTApplysettings(LUTChan)
			endif
			break
	endswitch
	return 0
End

//******************************************************************************************************
// Calls twoP_LUTtoDataProc, so user doesn't have to do it explicitly after selecting the checkbox
// Last Modified July 06 2009 by Jamie
Function twoP_LUT96CheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			STRUCT WMButtonAction ba
			ba.eventCode = 2
			twoP_LUTtoDataProc(ba)
			break
	endswitch
	return 0
End

//******************************************************************************************************
// Manages radio buttons for before first color modes, then calls Apply Image settings procedure for selected channel
// Last Modified 2025/07/22 by Jamie Boyd - new channel selction mode
Function twoP_LUTBeforeModeCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			Variable checked = cba.checked
			string theCheckBox = cba.ctrlName
			variable beforeMode
			variable hasScanGraph =0
			if(cmpStr("twoPscanGraph",WinList("twoPscanGraph", "", "" )) == 0)
				hasScanGraph =1
			endif
			strSwitch(theCheckBox)
				case "LUTBeforeUseFirstCheck":
					checkbox LUTBeforeUseFirstCheck win=twoP_Controls, value = 1
					checkbox LUTBeforeUseColorCheck win=twoP_Controls, value = 0
					checkBox LUTBeforeUseTransCheck  win=twoP_Controls, value = 0
					beforeMode = 0
					break
				case "LUTBeforeUseColorCheck":
					checkbox LUTBeforeUseColorCheck win=twoP_Controls, value = 1
					checkbox LUTBeforeUseFirstCheck win=twoP_Controls, value = 0
					checkBox LUTBeforeUseTransCheck  win=twoP_Controls, value = 0
					beforeMode = 1
					break
				case "LUTBeforeUseTransCheck":
					checkbox LUTBeforeUseTransCheck win=twoP_Controls, value = 1
					checkbox LUTBeforeUseFirstCheck win=twoP_Controls, value = 0
					checkbox LUTBeforeUseColorCheck win=twoP_Controls, value = 0
					beforeMode = 2
					break
			endSwitch
			SVAR LUTChan = root:Packages:twoP:examine:LUTChan
			NVAR/Z beforeModeG = $"root:Packages:twoP:examine:"  + LUTChan + "BeforeMode"
			if(!(NVAR_Exists(beforeModeG)))
				twoP_LUTmakeChanVars(LUTchan)
				NVAR beforeModeG = $"root:Packages:twoP:examine:"  + LUTChan + "BeforeMode"
			endif
			beforeModeG = beforeMode
			// Apply image settings
			if(WhichListItem("G" + LUTChan, childwindowlist("twoPscanGraph"), ";", 0,0) > -1)
				twoP_LUTApplysettings(LUTChan)
			endif
	
			break
	endswitch
	return 0
End

//******************************************************************************************************
// Manages color PopMenu for before first color modes, then calls Apply Image settings procedure for selected channel
// Last Modified 2025/07/22 by Jamie Boyd - new channel selction mode
Function twoP_LUTBeforeColorPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			Variable popNum = pa.popNum
			String popStr = pa.popStr
			// save changed value in appropriate global for selected channel
			SVAR LUTchan = root:Packages:twoP:examine:LUTChan
			SVAR/Z beforeColors = $"root:Packages:twoP:examine:" + LUTChan + "BeforeColors"
			if(!(SVAR_Exists(beforeCOlors)))
				twoP_LUTmakeChanVars(LUTchan)
				SVAR beforeColors = $"root:Packages:twoP:examine:" + LUTChan + "BeforeColors"
			endif
			// Strip opening and closing braces
			variable bcLen = strlen(popStr)
			beforeColors = popStr [1, bcLen-2]
			// Apply image settings
			if(WhichListItem("G" + LUTChan, childwindowlist("twoPscanGraph"), ";", 0,0) > -1)
				twoP_LUTApplysettings(LUTChan)
			endif
			break
	endswitch
	return 0
End

//******************************************************************************************************
// Manages radio buttons for after last color modes, then calls Apply Image settings procedure for selected channel
// Last Modified 2025/07/22 by Jamie Boyd - new channel selction mode
Function twoP_LUTAfterModeCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			Variable checked = cba.checked
			string theCheckBox = cba.ctrlName
			variable afterMode
			variable hasScanGraph =0
			if(cmpStr("twoPscanGraph",WinList("twoPscanGraph", "", "" )) == 0)
				hasScanGraph =1
			endif
			strSwitch(theCheckBox)
				case "LUTAfterUseLastCheck":
					checkBox LUTAfterUseLastCheck  win=twoP_Controls, value =1
					checkbox LUTAfterUseColorCheck win=twoP_Controls, value = 0
					checkBox LUTAfterUseTransCheck  win=twoP_Controls, value = 0
					afterMode = 0
					break
				case "LUTAfterUseColorCheck":
					checkbox LUTAfterUseColorCheck win=twoP_Controls, value = 1
					checkbox LUTAfterUseLastCheck win=twoP_Controls, value = 0
					checkBox LUTAfterUseTransCheck  win=twoP_Controls, value = 0
					afterMode = 1
					break
				case "LUTAfterUseTransCheck":
					checkbox LUTAfterUseTransCheck win=twoP_Controls, value =1
					checkbox LUTAfterUseLastCheck win=twoP_Controls, value = 0
					checkbox LUTAfterUseColorCheck win=twoP_Controls, value = 0
					afterMode = 2
					break
			endSwitch
			SVAR LUTchan = root:Packages:twoP:examine:LUTChan
			NVAR/Z afterModeG = $"root:Packages:twoP:examine:" + LUTChan + "AfterMode"
			if(!(NVAR_Exists(afterModeG)))
				twoP_LUTmakeChanVars(LUTchan)
				NVAR afterModeG = $"root:Packages:twoP:examine:" + LUTChan + "AfterMode"
			endif
			afterModeG = afterMode
			if(WhichListItem("G" + LUTChan, childwindowlist("twoPscanGraph"), ";", 0,0) > -1)
				twoP_LUTApplysettings(LUTChan)
			endif
			break
	endswitch
	return 0
End

//******************************************************************************************************
// Manages color PopMenu for after after last color modes, then calls Apply Image settings procedure for selected channel
// Last Modified 2025/07/25 by Jamie Boyd - new channel selction modeany channel you like
Function twoP_LUTAfterColorPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			Variable popNum = pa.popNum
			String popStr = pa.popStr
			SVAR LUTchan = root:Packages:twoP:examine:LUTChan
			// save changed value in appropriate global for selected channel
			SVAR/Z AfterColors = $"root:Packages:twoP:examine:" + LUTchan + "AfterColors"
			if(!(SVAR_Exists(AfterColors)))
				twoP_LUTmakeChanVars(LUTchan)
				SVAR AfterColors = $"root:Packages:twoP:examine:" + LUTchan + "AfterColors"
			endif
			// Strip opening and closing braces
			variable acLen = strlen(popStr)
			AfterColors = popStr [1, acLen-2]
			if(WhichListItem("G" + LUTChan, childwindowlist("twoPscanGraph"), ";", 0,0) > -1)
				twoP_LUTApplysettings(LUTChan)
			endif
			break
	endswitch
	return 0
End


//******************************************************************************************************
// Manages Auto LUT selection checkbox, then calls Apply Image settings procedure for selected channel
// Last Modified 2012/06/13 by Jamie Boyd
Function twoP_LUTAutoCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			SVAR LUTchan = root:Packages:twoP:examine:LUTChan
			twoP_LUTApplysettings(LUTchan)
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End


// ******************************************************************************************************
//-------------------------Code for Dynamic ROI ---------------------------------------------------------
//******************************************************************************************************

//****************************************************************************************************
// Lists channels for DROI, marking with checkmarks ones already displayed
// Last Modified: 2025/08/15 by Jamie Boyd
function/S twoP_DROIListChans()
	SVAR curScan = root:packages:twoP:examine:curScan
	SVAR/Z scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	if(SVAR_EXISTS(scanStr))
		string chanList = StringByKey("imChanDesc", scanStr, "=", "\r") + ",ratio"
		SVAR selChans = root:packages:twoP:examine:DROISelChans
		variable iChan, nChans = itemsInList(chanList, ",")
		string aChan, outList = ""
		for(iChan =0; iChan < nChans; iChan += 1)
			aChan = stringfromlist(iChan, chanList, ",")
			if(FindListItem(aChan, selChans, ",") > -1)
				outList += "\\M1!"  +num2char(18)
			endif
			outList += aChan + ";"
		endfor
		return outList
	else
		return ""
	endif
end

// ***********************************************************************************
// adds or removes DROI for selected channel
// Last Modified: 2025/08/18 by Jamie Boyd
Function twoP_DROIChansPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR selChans = root:packages:twoP:examine:DROISelChans
			if(FindListItem(pa.popStr, selChans, ",") > -1)  // removing a channel
				selChans = sortList(removeFromList(pa.popStr, selChans, ","), ",")
				doWindow/F twoP_DroiGraph
				if(V_Flag) // window was found
					removefromGraph/W=twoP_DroiGraph $"Droi_" + pa.popStr
					twoP_TraceShareYAxisSpace("twoP_DroiGraph")
				endif
			else
				selChans = sortList(addlistItem(pa.popStr, selChans, ","), ",") // adding a channel
				doWindow/F twoP_DroiGraph
				if(V_Flag) // window was found
					WAVE dROIWave = $"root:Packages:twoP:examine:DROI_" + pa.popStr
					appendtograph/w=twoP_DroiGraph /L= $"L_" + pa.popStr dROIWave
					ModifyGraph/w=twoP_DroiGraph  freePos($"L_" + pa.popStr)={dimoffset(dROIWave, 0),bottom}
					label/w=twoP_DroiGraph  $"L_" + pa.popStr "DROI " + pa.popStr
					ModifyGraph/w=twoP_DroiGraph  lblPos( $"L_" + pa.popStr)=60
					twoP_TraceShareYAxisSpace("twoP_DroiGraph")
				endif
			endif
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End



// ***********************************************************************************
// Sets top channel or bottom channel for doing a ratio for dynamic ROI
// Last Modified: 2026/06/16 by Jamie Boyd
Function twoP_DROIRatioPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			if (cmpStr (pa.ctrlName, "dROItopChanPopUp") ==0)
				SVAR Chan = root:packages:twoP:examine:DROITopChan
			elseif (cmpStr (pa.ctrlName, "dROIbottomChanPopUp") ==0)
				SVAR Chan = root:packages:twoP:examine:DROIBottomChan
			endif
			Chan =  pa.popStr
			break
	endswitch
	return 0
End


// **************************************************************************************
// Makes waves for dynamic ROI and displays DROI channels in a graph
// last modified 2025/08/16 by Jamie Boyd
Function twoP_DROICheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba
	switch( cba.eventCode )
		case 2: // mouse up
			Variable checked = cba.checked
			if(checked) // turn on DROI
				SVAR CurScan =root:Packages:twoP:examine:curScan
				SVAR scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
				variable mode = numberbykey("mode", scanStr, "=", "\r")
				if(!((mode == kTimeSeries) ||(mode == kZseries)))
					NVAR doDroi = root:packages:twoP:examine:doDROI
					doDroi =0
					return 1
				endif
				
				string ModeUnits = ""
				variable frameSize, zStart
				if(mode == kTimeSeries)
					modeUnits = "s"
					FrameSize = numberbykey("FrameTime", scanStr, "=", "\r")
					zStart = 0
				elseif(mode == kZseries)
					modeUnits = "m"
					FrameSize = numberbykey("zStepSize", scanStr, "=", "\r")
					zStart = numberbykey("zPos", scanStr, "=", "\r")
				endif
				variable ROIpnts = numberbykey("NumFrames", scanStr, "=", "\r")
				
				// make waves so they can be appened later, even if not selected now
				string aChan, imChans = StringByKey("imChanDesc", scanStr, "=", "\r") + ",ratio"
				variable iChan, nChans = itemsInList(imChans, ",")
				for(iChan = 0; iChan < nCHans; iChan += 1)
					aChan = stringFromList(iChan, imChans, ",")
					WAVE/Z roiWave = $"root:packages:twoP:examine:DROI_" + aChan
					if(waveExists(roiWave))
						redimension/n=(ROIpnts)roiWave
					else
						make/o/n=(ROIpnts)  $"root:packages:twoP:examine:DROI_" + aChan
						WAVE roiWave =  $"root:packages:twoP:examine:DROI_" + aChan
					endif
					SetScale/p x(zStart),(FrameSize),modeUnits, roiWave
				endfor

				// plot channels selected now
				SVAR selChans = root:packages:twoP:examine:DROISelChans
				nChans = itemsInList(selChans, ",")
				variable nAxes =0, iAxis
				string axisStr = "", anAxis
				for(iChan = 0; iChan < nCHans; iChan += 1)
					aChan = stringFromList(iChan, selChans, ",")
					nAxes +=1
					axisStr= AddListItem(aChan, axisStr, ";", INF)
				endfor
	
				// kill old graph
				doWindow/K twoP_DroiGraph
				// make new graph
				display/k=2/N=twoP_DroiGraph as "Dynamic ROI for " + CurScan
				variable axisFrac =(1-.02*(nAxes-1))/nAxes
				for(iAxis =0; iAxis < nAxes; iAxis += 1)
					anAxis = stringfromlist(iAxis, axisStr, ";")
					WAVE dROIWave = $"root:Packages:twoP:examine:Droi_" + anAxis
					appendtograph /L= $"L_" + anAxis dROIWave
					ModifyGraph freePos($"L_" + anAxis)={zStart,bottom}
					ModifyGraph axisEnab($"L_" +  anAxis)={(iAxis * axisFrac) +(iAxis * .01) ,((iAxis + 1) * axisFrac) +(iAxis* .01)}
					label $"L_" + anAxis "DROI " + stringfromlist(iAxis, axisStr)
					ModifyGraph lblPos( $"L_" + anAxis)=60
				endfor
				SetWindow twoP_DroiGraph hook(infoHook)= twoP_UtilSaveWinPosHook, hookevents = 2
				WC_WindowCoordinatesRestore("twoP_DroiGraph")
			else //kill old graph
				DoWindow/k twoP_DroiGraph
			endif
			break
	endSwitch
end



// ***************************************************************************************************
// --------------------------------- Controls for Showing 3D Stacks as Movies -------------------------
//******************************************************************************************************

// *******************************************************************************************************
// This procedure shows the different layers of the image, one after the other, in a movie, by starting a background task
// Last modified Sep 04 2009 by Jamie Boyd - used named background task
STATIC CONSTANT TWOPMOVIEFRAMERATE = 20
Function twoP_MovieProc(ba) : ButtonControl
	STRUCT WMButtonAction &ba
	
	switch( ba.eventCode )
		case 2: // mouse up
			if(cmpstr(WinList("twoPscanGraph", "", "WIN:1"), "twoPscanGraph") != 0)
				return 1
			endif			
			//Movie on or off? 
			controlinfo /w = twoP_Controls MovieButton
			string title =  StringByKey("title", S_recreation , "=" , ",")
			if((cmpstr(title, "\"movie\"\r")) == 0)
				Button MovieButton  win = twoP_Controls,title="Stop"
				CtrlNamedBackground DoMovie_Bkg, period=(60/TWOPMOVIEFRAMERATE), proc=twoP_Movie_Bkg
				CtrlNamedBackground DoMovie_Bkg, start
			else
				Button MovieButton  win = twoP_Controls,title="movie"
				CtrlNamedBackground DoMovie_Bkg, stop
			endif
			break
	endswitch
	return 0
End

//******************************************************************************************************
// background task to show movie
// Last modified:
// 2016/11/24 by Jamie Boyd
Function twoP_Movie_Bkg(s)		// This is the function that will be called periodically
	STRUCT WMBackgroundStruct &s
	
	if(cmpstr(WinList("twoPscanGraph", "", "WIN:1"), "twoPscanGraph") != 0)
		return 1
	endif		
	NVAR NumFrames =root:Packages:twoP:examine:Numframes
	NVAR CurFramePos = root:Packages:twoP:examine:CurFramePos
	// adjust frame position
	if(CurFramePos < NumFrames -1)
		CurFramePos += 1
	else
		CurFramePos = 0
	endif
	// call twoP_MovieDisplayFrame to display selected frame
	STRUCT WMSliderAction sa
	sa.eventCode = 1
	sa.curval = CurFramePos
	twoP_MovieDisplayFrame(sa)
	return 0	// Continue background task
End


//******************************************************************************************************
// moves frame position back/forward with each click of the corresponding button
// Last modified Sep 03 2009 by Jamie Boyd
Function twoP_MovieNextPrevious(ba) : ButtonControl
	STRUCT WMButtonAction &ba
	
	switch( ba.eventCode )
		case 2: // mouse up
			if((cmpstr(stringfromlist(0, WinList("twoPscanGraph", ";", "WIN:1" )), "twoPscanGraph")) != 0)
				return 1
			endif
			NVAR NumFrames =root:Packages:twoP:examine:Numframes
			NVAR CurFramePos = root:Packages:twoP:examine:CurFramePos
			SVAR curScan = root:Packages:twoP:examine:CurScan
			string scanPath, scanWaveName
			variable iChan
			if(cmpStr(ba.ctrlname, "PrevFrame") == 0)
				if(CurFramePos > 0)
					CurFramePos -= 1
				else
					CurFramePos = NumFrames -1
				endif
			else
				if(CurFramePos < NumFrames -1)
					CurFramePos += 1
				else
					CurFramePos = 0
				endif
			endif
			// call twoP_MovieDisplayFrame to display selected frame
			STRUCT WMSliderAction sa
			sa.eventCode = 1
			sa.curval = CurFramePos
			twoP_MovieDisplayFrame(sa)
			break
	endswitch
	return 0
End

//******************************************************************************************************
// Control for the frame position slider. Dragging the slider sets the image plane of the current scan in the scangraph window
// shift-dragging selects a range of frames over which to do an average (Time series) or a Maximum projection(Z series)
// Last modified 2026/07/26 by Jamie Boyd
Function twoP_MovieDisplayFrame(sa) : SliderControl
	STRUCT WMSliderAction &sa

	switch( sa.eventCode )
		case -1: // kill
			break
		default:
			if((cmpstr(stringfromlist(0, WinList("twoPscanGraph", ";", "WIN:1" )), "twoPscanGraph")) != 0)
				return 1
			endif
			Variable curval = sa.curval
			SVAR curScan = root:Packages:twoP:examine:CurScan
			SVAR scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
			string SubWinList =  RemoveFromList("GRGB;controlPanel", childwindowlist("twoPscanGraph"))
			string aChan
			variable iChan, nChans = ItemsInList(SubWinList, ";")
			string valueStr
			variable doRGB=0
			if(sa.eventCode & 1) // value set
				for(iChan =0; iChan < nChans; iChan +=1)
					sscanf  StringFromList(iChan, SubWinList),"G%s", aChan
					WAVE chanWave =  $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
					WAVE scanGraphWave  = $"root:packages:twoP:examine:scanGraph_" + aChan
					if(NumberByKey("mode", scanStr , "=", "\r") == kTimeSeries)
						sprintf valueStr "%.2W0Ps", curval* numberbyKey("frameTime", scanStr, "=", "\r")
					else // Z series
						sprintf valueStr "%.2W0Pm",  numberbyKey("zPos", scanStr, "=", "\r") + curval* numberbyKey("zStepSize", scanStr, "=", "\r")
					endif
					ProjectZSlice(chanWave, scanGraphWave, curval)
					TextBox/W = $"twoPscanGraph#G" + aChan/C/N=PosText/F=0/A=LT/X=0.00/Y=0.00 aChan + ": " + valueStr
					doRGB = 1
				endfor
			elseif((sa.eventCode & 2) &&(sa.eventMod & 2))
				// On mouse down AND shift key held, set global variable for start position of Kalman or Projection
				variable/G root:packages:twoP:examine:FrameSliderStart = sa.curval
				// if mouse up AND shift is held, do an Average(T series) or a Max Projection(zSeries) over the range from mouse down to mouse up
			elseif((sa.eventCode & 4) &&(sa.eventMod & 2))
				NVAR FrameSliderStart = root:packages:twoP:examine:FrameSliderStart
				NVAR/Z ProjStartFrame = root:packages:twoP:examine:ProjStartFrame
				NVAR/Z ProjEndFrame = root:packages:twoP:examine:ProjEndFrame
				if ((NVAR_Exists(ProjStartFrame)) && (NVAR_Exists(ProjEndFrame)))
					ProjStartFrame = FrameSliderStart
					ProjEndFrame = curVal
				endif
				variable mode = NumberByKey("mode", scanStr , "=", "\r")
				if(mode == kZSeries)
					variable stepSize = numberbyKey("zStepSize", scanStr, "=", "\r")
					variable zOffset =  numberbyKey("zPos", scanStr, "=", "\r")
					variable startz, endz
					if(FrameSliderStart < curval)
						startZ = zOffset + FrameSliderStart * stepSize
						endZ = zOffset + curval*stepSize
					else
						startZ = zOffset +  curVal * stepSize
						endZ = zOffset + FrameSliderStart * stepSize
					endif
					sprintf valueStr "%.2W0Pm to %.2W0Pm", startZ, endZ
					for(iChan =0; iChan < nChans; iChan +=1)
						sscanf  StringFromList(iChan, SubWinList),"G%s", aChan
						WAVE chanWave =  $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
						WAVE scanGraphWave  = $"root:packages:twoP:examine:scanGraph_" + aChan
						ProjectSpecFrames(chanWave, min(FrameSliderStart, sa.curval), max(FrameSliderStart, sa.curval), scanGraphWave, 0, 2, 1)
						TextBox/W = $"twoPscanGraph#G" + aChan/C/N=PosText/F=0/A=LT/X=0.00/Y=0.00 aChan + ": " + valueStr
						doRGB = 1
					endfor
				else // mode = time series
					variable frameTime = numberbyKey("FrameTime", scanStr, "=", "\r")
					if(FrameSliderStart < curVal)
						startZ = FrameSliderStart * frameTime
						endZ =  curval*frameTime
					else
						startZ = curVal * frameTime
						endZ =  FrameSliderStart * frameTime
					endif
					sprintf valueStr "%.2W0Ps to %.2W0Ps", startZ ,endZ
					for(iChan =0; iChan < nChans; iChan +=1)
						sscanf  StringFromList(iChan, SubWinList),"G%s", aChan
						WAVE chanWave =  $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
						WAVE scanGraphWave  = $"root:packages:twoP:examine:scanGraph_" + aChan
						KalmanSpecFrames(chanWave, min(FrameSliderStart, sa.curval), max(FrameSliderStart, sa.curval), scanGraphWave, 0,16)
						TextBox/W = $"twoPscanGraph#G" + aChan/C/N=PosText/F=0/A=LT/X=0.00/Y=0.00 aChan + ": " + valueStr
						doRGB = 1
					endfor
				endif
			endif
			// update RGB frame
			NVAR RGB_hasRGB = root:packages:twoP:examine:RGB_hasRGB
			if (doRGB && RGB_hasRGB)
				NVAR gThreadGroupID = root:packages:twoP:examine:rgbThreadGroupID
				newdatafolder/o :tdata
				variable/G :tdata:toDoG = 7
				ThreadGroupPutDF gThreadGroupID, :tdata
			endif
			break
	endswitch
	return 0
End


//******************************************************************************************************
// ------------------------------- Various Utility functions ------------------------------------------
//******************************************************************************************************


// ***************************************************
// hook function to save window position
// Last modified: 2025/08/08 by Jamie Boyd
Function twoP_UtilSaveWinPosHook(s)
	STRUCT WMWinHookStruct &s
	
	if(s.eventCode ==2)
		WC_WindowCoordinatesSave(s.WinName)
	endif
	return 0
end

// *********************************** twoP_TraceFindOnAxis **********************************************************
// Returns the name of a trace, any trace, displayed on the given Y-axis of the graph.
// Useful for putting a cursor on a trace when you have multiple axes
// Last modified: 2026/09/10 by Jamie Boyd
function/S twoP_TraceFindOnAxis(theGraph, theAxis)
	string theGraph
	string theAxis
	
	string traceList = TraceNameList(theGraph, ";", 1 )
	string aTrace, infoStr
	variable iTrace, nTraces= itemsinlist (traceList)
	for (iTrace =0; iTrace < nTraces; iTrace +=1)
		aTrace = stringFromList(iTrace, traceList)
		infoStr = traceInfo (theGraph, aTrace, 0)
		if (CmpStr (theAxis,  stringbykey ("YAXIS", infoStr)) ==0)
			return aTrace
		endif
	endfor
	return ""
end

// **************************************** twoP_TraceCopyAppearance ****************************
// Copies trace appearance from a traceInfo recreation string (RecStringP) and applies it
// to a trace (traceName) displayed on the graph graphName. Get a recreation string like so:
// string RecStringP = TraceInfo("twoP_TracesGraph", "Scan_001_R1_ch2avg", 0)
// Last Modified: 2026/09/11 by Jamie Boyd
function twoP_TraceCopyAppearance(RecStringP, graphName, traceName)
	string RecStringP
	string graphName
	string traceName
	
	// Copy just the recreation part of the input string, skipping the first part of the string
	// which is not trace appearance related. The recreation part is a semicolon-separated list
	// of modifyGraph commands where "x" stands in for the trace name, e.g. zmrkSize(x)=0
	string RecStr = RecStringP [strsearch (RecStringP, "RECREATION", 0) + 11, strlen (RecStringP) -1]
	// replace the "x" in all the commands with the tracename.
	// use "(x)" instead of plain "x" to avoid "x" as part of a command, e.g., zColorMax
	RecStr =  replaceString("(x)", RecStr, "(" + traceName + ")")
	// iterate through the list of commands, generating a modifyGraph command and executing it
	variable iRecCommand, nRecCommands = itemsinlist (RecStr)
	string aCommand
	for (iRecCommand = 0; iRecCommand < nRecCommands; iRecCommand += 1)
		sprintf aCommand, "modifyGraph/W=%s %s", graphName, stringfromlist (iRecCommand, RecStr)
		execute aCommand
	endfor
end


// **********************************************************************************
// shares left axis space for all the channels - run after adding or removing a channel
// Last Modified: 2026/09/13 by Jamie Boyd
Function twoP_TraceShareYAxisSpace(graphName)
	string graphName
	
	string LeftAxes = removefromlist("bottom", axisList(graphName), ";")
	variable iAxis, nAxes = itemsinList(LeftAxes, ";")
	variable axisFrac =(1-.02*(nAxes-1))/nAxes
	string anAixs
	for(iAxis  =0; iAxis < nAxes; iAxis +=1)
		anAixs = stringFromList(iAxis, LeftAxes, ";")
		ModifyGraph/W= $graphName axisEnab($anAixs)={(iAxis * axisFrac) +(iAxis * .01) ,((iAxis + 1) * axisFrac) +(iAxis * .01)}
	endfor
end


//******************************************************************************************************
// Draws a nice scale-bar on an image using scaling of bottom axis
// Last modified Aug 31 2011 by Jamie Boyd
Function twoP_UtilDrawScaleBar()
	
	//Get the marquee coordinates and calculate xsize as distance between left and right
	string vAxis = "left", hAxis = "bottom"
	string axes = axislist("")
	if((whichlistItem("left", axes, ";")) == -1)
		if((whichlistItem("right", axes, ";")) == -1)
			doAlert 0, "Neither left nor right vertical axes were found."
		else
			vAxis = "right"
		endif
	endif
	if((whichlistItem("bottom", axes, ";")) == -1)
		if((whichlistItem("top", axes, ";")) == -1)
			doAlert 0, "Neither top nor bottom horizontal axes were found."
		else
			hAxis = "top"
		endif
	endif
	string leftAxisUnits = stringByKey("UNITS", AxisInfo("", vAxis), ":", ";")
	string bottomAxisUnits = stringByKey("UNITS", AxisInfo("", hAxis), ":", ";")
	//Get the marquee coordinates and calculate xsize as distance between left and right
	GetMarquee/K $vAxis, $hAxis
	variable xSize = abs((V_right - V_left))
	//Chop xSize to a nice round number to draw a scalebar
	if((xSize < 2e06) &&(xSize > 1e06))
		xSize = 1e06
	elseif(xSize > 5e05)
		xSize = 5e05
	elseif(xSize > 2e05)
		xSize = 2e05
	elseif(xSize > 1e05)
		xSize = 1e05
	elseif(xSize > 5e04)
		xSize = 5e04
	elseif(xSize > 2e04)
		xSize = 2e04
	elseif(xSize > 1e04)
		xSize = 1e04
	elseif(xSize > 5e03)
		xSize = 5e03
	elseif(xSize > 2e03)
		xSize = 2e03
	elseif(xSize > 1e03)
		xSize = 1e03
	elseif(xSize > 5e02)
		xSize = 5e02
	elseif(xSize > 2e02)
		xSize = 2e02
	elseif(xSize > 1e02)
		xSize = 1e02
	elseif(xSize > 5e01)
		xSize = 5e01
	elseif(xSize > 2e01)
		xSize = 2e01
	elseif(xSize > 1e01)
		xSize = 1e01
	elseif(xSize > 5)
		xSize = 5
	elseif(xSize > 2)
		xSize = 2
	elseif(xSize > 1)
		xSize = 1
	elseif(xSize > 5e-01)
		xSize = 5e-01
	elseif(xSize > 2e-01)
		xSize = 2e-01
	elseif(xSize > 1e-01)
		xSize = 1e-01
	elseif(xSize > 5e-02)
		xSize = 5e-02
	elseif(xSize > 2e-02)
		xSize = 2e-02
	elseif(xSize > 1e-02)
		xSize = 1e-02
	elseif(xSize > 5e-03)
		xSize = 5e-03
	elseif(xSize > 2e-03)
		xSize = 2e-03
	elseif(xSize > 1e-03)
		xSize = 1e-03
	elseif(xSize > 5e-04)
		xSize = 5e-04
	elseif(xSize > 2e-04)
		xSize = 2e-01
	elseif(xSize > 1e-04)
		xSize = 1e-04
	elseif(xSize > 5e-05)
		xSize = 5e-05
	elseif(xSize > 2e-05)
		xSize = 2e-05
	elseif(xSize > 1e-05)
		xSize = 1e-05
	elseif(xSize > 5e-06)
		xSize = 5e-06
	elseif(xSize > 2e-06)
		xSize = 2e-06
	elseif(xSize > 1e-06)
		xSize = 1e-06
	elseif(xSize > 5e-07)
		xSize = 5e-06
	elseif(xSize > 2e-07)
		xSize = 2e-06
	elseif(xSize > 1e-07)
		xSize = 1e-07
	elseif(xSize > 5e-08)
		xSize = 5e-08
	elseif(xSize > 2e-08)
		xSize = 2e-08
	elseif(xSize > 1e-08)
		xSize = 1e-08
	elseif(xSize > 5e-09)
		xSize = 5e-09
	elseif(xSize > 2e-09)
		xSize = 2e-09
	elseif(xSize > 1e-09)
		xSize = 1e-09
	elseif(xSize > 5e-10)
		xSize = 5e-10
	elseif(xSize > 2e-10)
		xSize = 2e-10
	elseif(xSize > 1e-10)
		xSize = 1e-10
	endif
	//The average y-position of the selected area will be horizontal position of scalebar
	variable yPos =(V_bottom + V_top)/2
	//Draw the scalebar
	if(getkeyState(0) & 4)
		SetDrawLayer/K ProgFront // using /K kills any old drawing(like previous scalebar) that might be lying around
	else
		SetDrawLayer ProgFront 
	endif
	SetDrawEnv xcoord=$hAxis, ycoord=$Vaxis // need to use graph axis coordinates 
	SetDrawEnv linethick=5
	SetDrawEnv linefgc=(65535,65535,65535) // color = white
	DrawLine  V_left, yPos,(V_left + xSize), yPos
	// print scalebar length a little bit above the scale bar, so add a return on the end and middle align text for Y
	// center adjust text for X to position in center of scale bar
	string valueStr
	sprintf valueStr "%.0W1P%s\r", xSize, bottomAxisUnits
	SetDrawEnv textrgb=(65535,65535,65535),textxjust = 1, textyjust=1, xcoord=$hAxis, ycoord=$vAxis,fstyle=1
	DrawText V_left +(xSize/2),yPos,valueStr
	// If left and bottom axes are in different units, draw a scalebar for left axis as well
	if(cmpStr(leftAxisUnits, bottomAxisUnits) != 0)
		variable ySize = abs((V_bottom - V_top))
		variable xPos =(V_left + V_right)/2
		//Chop ySize to a nice round number to draw a scalebar
		if((ySize < 2e06) &&(ySize > 1e06))
			ySize = 1e06
		elseif(ySize > 5e05)
			ySize = 5e05
		elseif(ySize > 2e05)
			ySize = 2e05
		elseif(ySize > 1e05)
			ySize = 1e05
		elseif(ySize > 5e04)
			ySize = 5e04
		elseif(ySize > 2e04)
			ySize = 2e04
		elseif(ySize > 1e04)
			ySize = 1e04
		elseif(ySize > 5e03)
			ySize = 5e03
		elseif(ySize > 2e03)
			ySize = 2e03
		elseif(ySize > 1e03)
			ySize = 1e03
		elseif(ySize > 5e02)
			ySize = 5e02
		elseif(ySize > 2e02)
			ySize = 2e02
		elseif(ySize > 1e02)
			ySize = 1e02
		elseif(ySize > 5e01)
			ySize = 5e01
		elseif(ySize > 2e01)
			ySize = 2e01
		elseif(ySize > 1e01)
			ySize = 1e01
		elseif(ySize > 5)
			ySize = 5
		elseif(ySize > 2)
			ySize = 2
		elseif(ySize > 1)
			ySize = 1
		elseif(ySize > 5e-01)
			ySize = 5e-01
		elseif(ySize > 2e-01)
			ySize = 2e-01
		elseif(ySize > 1e-01)
			ySize = 1e-01
		elseif(ySize > 5e-02)
			ySize = 5e-02
		elseif(ySize > 2e-02)
			ySize = 2e-02
		elseif(ySize > 1e-02)
			ySize = 1e-02
		elseif(ySize > 5e-03)
			ySize = 5e-03
		elseif(ySize > 2e-03)
			ySize = 2e-03
		elseif(ySize > 1e-03)
			ySize = 1e-03
		elseif(ySize > 5e-04)
			ySize = 5e-04
		elseif(ySize > 2e-04)
			ySize = 2e-01
		elseif(ySize > 1e-04)
			ySize = 1e-04
		elseif(ySize > 5e-05)
			ySize = 5e-05
		elseif(ySize > 2e-05)
			ySize = 2e-05
		elseif(ySize > 1e-05)
			ySize = 1e-05
		elseif(ySize > 5e-06)
			ySize = 5e-06
		elseif(ySize > 2e-06)
			ySize = 2e-06
		elseif(ySize > 1e-06)
			ySize = 1e-06
		elseif(ySize > 5e-07)
			ySize = 5e-06
		elseif(ySize > 2e-07)
			ySize = 2e-06
		elseif(ySize > 1e-07)
			ySize = 1e-07
		elseif(ySize > 5e-08)
			ySize = 5e-08
		elseif(ySize > 2e-08)
			ySize = 2e-08
		elseif(ySize > 1e-08)
			ySize = 1e-08
		elseif(ySize > 5e-09)
			ySize = 5e-09
		elseif(ySize > 2e-09)
			ySize = 2e-09
		elseif(ySize > 1e-09)
			ySize = 1e-09
		elseif(ySize > 5e-10)
			ySize = 5e-10
		elseif(ySize > 2e-10)
			ySize = 2e-10
		elseif(ySize > 1e-10)
			ySize = 1e-10
		endif
		//Draw the scalebar
		SetDrawLayer ProgFront
		SetDrawEnv xcoord=$hAxis, ycoord=$vAxis // need to use graph axis coordinates(this will fail if data are plotted on other axes than bottom and left)
		SetDrawEnv linethick=5
		SetDrawEnv linefgc=(65535,65535,65535) // color = white
		DrawLine  V_left, yPos, V_left,(yPos + ySize)
		
		sprintf valueStr "%.0W1P%s\r", ySize, leftAxisUnits
		SetDrawEnv textrgb=(65535,65535,65535),textxjust = 1, textyjust=1, textrot=90, xcoord=$hAxis, ycoord=$vAxis,fstyle=1
		DrawText V_left ,yPos +(ySize/2),valueStr
		SetDrawLayer UserFront
	endif
end

//******************************************************************************************************
// Measures distances corresponding to the width and height of the marquee using left and bottom axes scaling
// Last Modified May 25 2010 by Jamie Boyd
Function twoP_UtilMeasureMarquee()
	string vAxis = "left", hAxis = "bottom"
	string axes = axislist("")
	if((whichlistItem("left", axes, ";")) == -1)
		if((whichlistItem("right", axes, ";")) == -1)
			doAlert 0, "Neither left nor right vertical axes were found."
			return 1
		else
			vAxis = "right"
		endif
	endif
	if((whichlistItem("bottom", axes, ";")) == -1)
		if((whichlistItem("top", axes, ";")) == -1)
			doAlert 0, "Neither top nor bottom horizontal axes were found."
			return 1
		else
			hAxis = "top"
		endif
	endif
	//Get the marquee coordinates and calculate xsize as distance between left and right
	GetMarquee/K $vAxis, $hAxis
	string leftAxisUnits = stringByKey("UNITS", AxisInfo("", vAxis), ":", ";")
	string bottomAxisUnits = stringByKey("UNITS", AxisInfo("", hAxis), ":", ";")
	variable xSize = abs((V_right - V_left))
	variable ySize = abs((V_bottom - V_top))
	printf  "The meaured X distance was %.2W1P%s\r", xSize, bottomAxisUnits
	printf  "The meaured Y distance was %.2W1P%s\r", ySize, leftAxisUnits
	if(cmpStr(leftAxisUnits, bottomAxisUnits) == 0)
		printf "The diagonal distance was %.2W1P%s\r", sqrt(xSize^2 + ySize^2), leftAxisUnits
	else
		printf "Velocity(rise/run) = %.2W1P%s/%s\r", xSize/ysize, bottomAxisUnits, leftAxisUnits
	endif
end


// ************************** twoP_getScansByKeyValue *******************************************
// this function returns a list of scans whose user-entered experiment notes have 
// an entry for theKey with a value matching requestedValues
// Last Modified: 2026/09/10 by Jamie Boyd
function/S twoP_getScansByKeyValue(theKey, requestedValues)
	String theKey			// the key to look for
	String requestedValues	// the value we need to match

	// make a datafolder reference to the folder where the scans are
	DFREF twoPscansDFR = root:twoP_Scans
	String scanName
	String expNote
	String ReturnList = ""
	String value
	Variable index = 0	// incremented each time we get a folder
	// iterate through all the data folders in root:twoP_Scans:
	// Each data folder corresponds to a single scan
	do
		// get the name of the next data folder, the 4 selects
		// data folders instead of other Igor objects like
		// Strings or Waves
		scanName = GetIndexedObjNameDFR(twoPscansDFR, 4, index)
		// if length of string scanName is 0, there are no more folders
		// so we break out of the loop and return the list
		if (strlen (scanName) == 0)
			break
		endif
		// make a reference to the Info String for this scan
		SVAR infoStr = $"root:twoP_Scans:" + scanName + ":" + scanName + "_info"
		// Get the experiment note from the Info String
		// with StringByKey, using "=" as key separator
		// and "\r" (return) as list separator.
		expNote = StringByKey("ExpNote", infoStr, "=", "\r")
		// Get the value associated with theKey from the experiment
		// using StringByKey with ":" as key separator and ";" as
		// list separator. Because these are the defaults, we could
		// omit them from the arguments.
		// StringByKey with
		value = StringByKey (theKey, expNote, ":", ";")
		// if the value matches the requestedValue, add ScanName to
		// the list we will return.
		//if (StringMatch(value, requestedValue))
		if (WhichListItem(value, requestedValues, ";", 0,0) >= 0)
			returnList = AddListItem(scanName, returnList)
			// or modify the code to do your analysis on this scan.
		endif
		// increment the index so we get the next scan next time
		index += 1
		// while (1) for infinite loop, we increment counter and break
		// from within the loop itself
	while (1)
	return ReturnList
end



//******************************************************************************************************
// This little function returns the full path to the wave for the given channel of the currenrt scan
Function/S sChan(chan)
	string chan
	
	SVAR curScan = root:packages:twoP:examine:curScan
	String chanWavePath =  "root:twoP_Scans:" + curScan + ":" + curScan + "_" + chan
	WAVE/Z chanWave = $chanWavePath
	if (!(WaveExists (chanWave)))
		chanWavePath = ""
	endif
	return chanWavePath
end


// This little function returns the full path to the current scan for channel 1
Function/S sc1()
	return sChan("ch1")
end

//******************************************************************************************************
// This little function returns the full path to the current scan for channel 2
Function/S sc2()
	return sChan("ch2")
end


//******************************************************************************************************
// this little function returns the note for the current scan
Function/S sInfo()
	SVAR curScan = root:packages:twoP:examine:curScan
	SVAR curScanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	return curScanStr
end










// *******************************************************************************
// changes key value separator used in scan info notes from ":" to "="
// this was done so users can have the default key:value; for experiement notes
function changeNoteSeps()
	
	string scanList = GUIPListObjs("root:twoP_Scans:" , 4, "*",0, "")
	variable iScan,nScans= itemsinlist (scanList, ";")
	string aScan
	for (iScan=0; iScan < nScans; iScan +=1)
		aScan= stringFromlist (iScan, scanList, ";")
		SVAR noteStr = $"root:twoP_Scans:" + aScan + ":" + aScan + "_info"
		noteStr = replaceString (":", noteStr, "=")
		noteStr = replaceString ("Xpos", noteStr, "Xoffset")
		noteStr = replaceString ("Ypos", noteStr, "Yoffset")
	endfor
end
