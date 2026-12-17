#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3				// Use modern global access method and strict wave access
#pragma DefaultTab={3,20,4}		// Set default tab width in Igor Pro 9 and later
#pragma version = 2.1  			// Last Modified: 2026/12/16 by Jamie Boyd.
#pragma IgorVersion = 7			// Not sure about this. Perhaps some Igor 9isms have slipped in

#include "twoP_threeD"			// For grayscale stacks


// **************************************** TwoPexStacks ****************************************************
// ------------------ Part of twoPhoton - Scanning Laser Microscopy with Igor Pro and NI-DAQmx --------------
// ----------------------------------------------------------------------------------------------------------
// ---------  Code for the Stacks Tab on the Examine tab control - Does projections and filtering -----------
// **********************************************************************************************************


// *************************** TwoPexStacks_add ******************************************************
// function for adding the Stacks tab
// Last Modified: 2026/12/14 by Jamie Boyd
Function TwoPexStacks_add (able)
	variable able
	
	// Globals for Stacks Tab
	string/G root:Packages:twoP:examine:StacksSelChans
	variable/G root:packages:twoP:examine:ProjStartFrame
	variable/G root:packages:twoP:examine:ProjEndFrame
	variable/G root:packages:twoP:examine:ProjMode = 0
	string/G root:Packages:twoP:examine:ProjOutName
	String/G root:Packages:twoP:examine:FiltOutName
	string/G root:Packages:twoP:examine:ProjDiff1
	string/G root:Packages:twoP:examine:ProjDiff2
	string/G root:Packages:twoP:examine:Slicer_RGB_RedChan = "BLACK"
	string/G root:Packages:twoP:examine:Slicer_RGB_GreenChan = "BLACK"
	string/G root:Packages:twoP:examine:Slicer_RGB_BlueChan = "BLACK"
	// controls for Stacks Tab
	// choose channel
	PopupMenu StackChansPopmenu, win =twoP_Controls,pos={13.00,415.00},size={55.00,20.00},bodyWidth=55,proc=twoPexStacks_ChanPopMenuProc
	PopupMenu StackChansPopmenu, win =twoP_Controls,title="Chan",fSize=12
	PopupMenu StackChansPopmenu, win =twoP_Controls,disable = able
	PopupMenu StackChansPopmenu, win =twoP_Controls,mode=0,value=#"twoPexStacks_ListChans()"
	TitleBox SelStacksChansTitle, win =twoP_Controls,pos={73.00,417.00},size={19.00,15.00},fSize=12,frame=0
	TitleBox SelStacksChansTitle, win =twoP_Controls,variable=root:Packages:twoP:examine:StacksSelChans
	TitleBox SelStacksChansTitle, win =twoP_Controls, disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","PopupMenu StackChansPopmenu 0;TitleBox SelStacksChansTitle 0;",applyAbleState=0)
	// Projections
	GroupBox ProjectionsGroup, win =twoP_Controls, pos={7.00,443.00},size={327.00,100.00},title="Projections",fSize=12,frame=0
	GroupBox ProjectionsGroup, win =twoP_Controls, disable=able
	Button ProjectImageButton, win =twoP_Controls,pos={13.00,463.00},size={51.00,20.00},proc=twoPstacks_ProjectImageProc,title="Proj"
	Button ProjectImageButton, win =twoP_Controls, disable = able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","GroupBox ProjectionsGroup 0;Button ProjectImageButton 0;",applyAbleState=0)
	SetVariable StacksProjStartSetvariable, win =twoP_Controls, pos={75.00,465.00},size={76.00,18.00}
	SetVariable StacksProjStartSetvariable, win =twoP_Controls, title="First",fSize=12
	SetVariable StacksProjStartSetvariable, win =twoP_Controls, limits={0,inf,1},value=root:Packages:twoP:examine:ProjStartFrame
	SetVariable StacksProjStartSetvariable, win =twoP_Controls, disable = able
	SetVariable StacksProjEndSetvariable, win =twoP_Controls, pos={157.00,465.00},size={71.00,18.00}
	SetVariable StacksProjEndSetvariable, win =twoP_Controls, title="Last",fSize=12
	SetVariable StacksProjEndSetvariable, win =twoP_Controls, limits={1,inf,1},value=root:Packages:twoP:examine:ProjEndFrame
	SetVariable StacksProjEndSetvariable, win =twoP_Controls, disable = able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","SetVariable StacksProjStartSetvariable 0, 0;SetVariable StacksProjEndSetvariable 0;",applyAbleState=0)
	CheckBox StacksAvgCheck win =twoP_Controls, pos={240.00,466.00},size={38.00,15.00},proc=twoPexStacks_ProjModeCheckProc
	CheckBox StacksAvgCheck,fSize=12,value=1,mode=1,title="Avg", disable = able
	CheckBox StacksMaxCheck win =twoP_Controls, pos={287.00,466.00},size={40.00,15.00},proc=twoPexStacks_ProjModeCheckProc
	CheckBox StacksMaxCheck,fSize=12,value=0, mode=1, title="Max", disable = able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","CheckBox StacksAvgCheck 0;CheckBox StacksMaxCheck 0;",applyAbleState=0)
	SetVariable StacksOutNameSetvar, win =twoP_Controls,pos={11.00,493.00},size={195.00,18.00}
	SetVariable StacksOutNameSetvar, win =twoP_Controls,title="OutPut Name",fSize=12
	SetVariable StacksOutNameSetvar, win =twoP_Controls,value=root:Packages:twoP:examine:ProjOutName
	SetVariable StacksOutNameSetvar, win =twoP_Controls,disable=able
	PopupMenu DisplayProjsPopMenu, win =twoP_Controls,pos={216.00,493.00},size={103.00,20.00},proc=twoPexStacks_DisplayProjectImProc
	PopupMenu DisplayProjsPopMenu, win =twoP_Controls,title="Display Proj"
	PopupMenu DisplayProjsPopMenu, win =twoP_Controls,mode=0,value=#"GUIPListWavesbyNoteKey (\"root:twoP_Scans:\" + root:packages:twoP:examine:curScan, \"ProjType\", \"*\", 0,  \"\\\\M1(No Projections\", listSepStr=\"\\r\", keySepStr=\":\")"
	PopupMenu DisplayProjsPopMenu, win =twoP_Controls,disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","PopupMenu DisplayProjsPopMenu 0;SetVariable StacksOutNameSetvar 0;",applyAbleState=0)
	Button AvgDiffButton, win =twoP_Controls,pos={10.00,518.00},size={45.00,20.00},proc=twoPexStacks_ProjSubtracterProc
	Button AvgDiffButton, win =twoP_Controls,title="Diff",fSize=13
	Button AvgDiffButton, win =twoP_Controls, disable=able
	PopupMenu StackDiffPopMenu1, win =twoP_Controls,pos={58.00,518.00},size={20.00,20.00},proc=twoPexStacks_SetDiffPopMenuProc
	PopupMenu StackDiffPopMenu1, win =twoP_Controls,mode=0,value=#"GUIPListWavesbyNoteKey (\"root:twoP_Scans:\" + root:packages:twoP:examine:curScan, \"ProjType\", \"*\", 0,  \"\\\\M1(No Projections\", listSepStr=\"\\r\", keySepStr=\":\")"
	PopupMenu StackDiffPopMenu1, win =twoP_Controls, disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","Button AvgDiffButton 0;PopupMenu StackDiffPopMenu1 0;PopupMenu StackDiffPopMenu2 0;",applyAbleState=0)
	SetVariable StacksDiff1Setvar, win =twoP_Controls,pos={80.00,519.00},size={94.00,18.00},title=" "
	SetVariable StacksDiff1Setvar, win =twoP_Controls,fSize=12,frame=0
	SetVariable StacksDiff1Setvar, win =twoP_Controls,value=root:Packages:twoP:examine:ProjDiff1,noedit=1
	SetVariable StacksDiff1Setvar, win =twoP_Controls,disable=able
	PopupMenu StackDiffPopMenu2, win =twoP_Controls,pos={188.00,518.00},size={42.00,20.00},proc=twoPexStacks_SetDiffPopMenuProc
	PopupMenu StackDiffPopMenu2, win =twoP_Controls,title="-"
	PopupMenu StackDiffPopMenu2, win =twoP_Controls,mode=0,value=#"GUIPListWavesbyNoteKey (\"root:twoP_Scans:\" + root:packages:twoP:examine:curScan, \"ProjType\", \"*\", 0,  \"\\\\M1(No Projections\", listSepStr=\"\\r\", keySepStr=\":\")"
	PopupMenu StackDiffPopMenu2, win =twoP_Controls,disable=able
	SetVariable StacksDiff2Setvar, win =twoP_Controls,pos={233.00,519.00},size={96.00,18.00},title=" "
	SetVariable StacksDiff2Setvar, win =twoP_Controls,fSize=12,frame=0
	SetVariable StacksDiff2Setvar, win =twoP_Controls,value=root:Packages:twoP:examine:ProjDiff2,noedit=1
	SetVariable StacksDiff2Setvar, win =twoP_Controls,disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","SetVariable StacksDiff1Setvar 0;SetVariable StacksDiff2Setvar 0;",applyAbleState=0)
	// filering
	GroupBox FilterGroup, win =twoP_Controls,pos={7.00,548.00},size={326.00,74.00}
	GroupBox FilterGroup, win =twoP_Controls,title="Spatial Filtering",fSize=12,frame=0
	GroupBox FilterGroup, win =twoP_Controls,disable=able
	Button FilterButton, win =twoP_Controls,pos={12.00,566.00},size={52.00,20.00},proc=twoPexStacks_FilterButtonProc
	Button FilterButton, win =twoP_Controls,title="Filter"
	Button FilterButton, win =twoP_Controls,disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","GroupBox FilterGroup 0;Button FilterButton 0;",applyAbleState=0)
	PopupMenu FilterTypePopUp, win =twoP_Controls,pos={72.00,565.00},size={108.00,20.00},title="Type",fSize=12
	PopupMenu FilterTypePopUp, win =twoP_Controls,mode=2,popvalue="Median",value=#"\"Gaus;Median;\""
	PopupMenu FilterTypePopUp, win =twoP_Controls,disable=able
	PopupMenu FilterWidthPopUp, win =twoP_Controls,pos={186.00,564.00},size={80.00,20.00}
	PopupMenu FilterWidthPopUp, win =twoP_Controls,title="Width",fSize=12
	PopupMenu FilterWidthPopUp, win =twoP_Controls,mode=1,popvalue="3",value=#"\"3;5;7;9;11;13;15;\""
	PopupMenu FilterWidthPopUp, win =twoP_Controls,disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","PopupMenu FilterTypePopUp 0;PopupMenu FilterWidthPopUp 0;",applyAbleState=0)
	CheckBox FIltNewScanCheck, win =twoP_Controls,pos={11.00,593.00},size={74.00,16.00}
	CheckBox FIltNewScanCheck, win =twoP_Controls,title="New Scan"
	CheckBox FIltNewScanCheck, win =twoP_Controls,help={"If checked, a filtered wave will be placed in a new scan folder with the given name, else the original wave will be overwritten"}
	CheckBox FIltNewScanCheck, win =twoP_Controls,fSize=12,value=1
	CheckBox FIltNewScanCheck, disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","CheckBox FiltNewScanCheck 0;",applyAbleState=0)
	SetVariable StacksfiltOutNameSetvar, win =twoP_Controls,pos={89.00,592.00},size={175.00,18.00}
	SetVariable StacksfiltOutNameSetvar, win =twoP_Controls,value=root:Packages:twoP:examine:FiltOutName
	SetVariable StacksfiltOutNameSetvar, win =twoP_Controls,title="name",fSize=12
	SetVariable StacksfiltOutNameSetvar, win =twoP_Controls,disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","SetVariable StacksfiltOutNameSetvar 0;",applyAbleState=0)
	// 3D slicer
	Button ThreeDSliceButton win =twoP_Controls, pos={10.00,628.00},size={64.00,20.00},proc=twoPexStacks_3DslicerProc
	Button ThreeDSliceButton win =twoP_Controls, title="3D-Slicer",fSize=12,disable=able
	CheckBox SlicerRGBcheck win =twoP_Controls,pos={83.00,630.00},size={42.00,16.00},title="RGB"
	CheckBox SlicerRGBcheck win =twoP_Controls,fSize=12,value=0, disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","Button ThreeDSliceButton 0;CheckBox SlicerRGBcheck 0;",applyAbleState=0)
	PopupMenu SlicerRedPopMenu win =twoP_Controls, pos={129.00,628.00},size={32.00,20.00},bodyWidth=32,proc=twoPexStacks_RGBPopMenuProc
	PopupMenu SlicerRedPopMenu win =twoP_Controls,title="R",fSize=12,fColor=(65535,0,0)
	PopupMenu SlicerRedPopMenu win =twoP_Controls,mode=0,value=#"twoP_ScanListImChans()+\";BLACK\"", disable=able
	TitleBox SlicerRedChanTitle win =twoP_Controls,pos={163.00,630.00},size={19.00,15.00},fSize=12,frame=0
	TitleBox SlicerRedChanTitle win =twoP_Controls, variable=root:Packages:twoP:examine:Slicer_RGB_RedChan,disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","PopupMenu SlicerRedPopMenu 0;TitleBox SlicerRedChanTitle 0;",applyAbleState=0)
	PopupMenu SlicerGreenPopMenu win =twoP_Controls,pos={194.00,628.00},size={32.00,20.00},bodyWidth=32,proc=twoPexStacks_RGBPopMenuProc
	PopupMenu SlicerGreenPopMenu win =twoP_Controls,title="G",fSize=12, mode=0,value=#"twoP_ScanListImChans()+\";BLACK\"", disable=able
	TitleBox SLicerGreenChanTitle win =twoP_Controls,pos={229.00,630.00},size={21.00,15.00},fSize=12, frame = 0
	TitleBox SLicerGreenChanTitle win =twoP_Controls,variable=root:Packages:twoP:examine:Slicer_RGB_GreenChan, disable=able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","PopupMenu SlicerGreenPopMenu 0;TitleBox SlicerGreenChanTitle 0;",applyAbleState=0)
	PopupMenu SlicerBluePopmenu win =twoP_Controls,pos={259.00,628.00},size={32.00,20.00},bodyWidth=32,proc=twoPexStacks_RGBPopMenuProc
	PopupMenu SLicerBluePopmenu win =twoP_Controls,title="B",fSize=12,mode=0,value=#"twoP_ScanListImChans()+\";BLACK\"", disable = able
	TitleBox SlicerBlueChanTitle win =twoP_Controls,pos={293.00,630.00},size={39.00,15.00},fSize=12,frame=0
	TitleBox SLicerBlueChanTitle win =twoP_Controls,variable=root:Packages:twoP:examine:Slicer_RGB_BlueChan, disable = able
	GUIPTabAddCtrls ("twoP_Controls", "ExamineTabCtrl", "Stacks","PopupMenu SlicerBluePopMenu 0;TitleBox SLicerBlueChanTitle 0;",applyAbleState=0)

end


//**************************************** twoPexStacks_Update *******************************************************
// The update function runs whenwver a new scan is chosen. It sets the base output name for a projection to
// current scan plus "_AVG" or "_MAX" depending on Avg/Max radio button choice and
// sets the base output name for a filtered stack to the name of the current scan + "_f"
// last modified 2026/12/14 by Jamie Boyd
Function twoPexStacks_Update()
	SVAR curScan =root:packages:twoP:examine:curScan
	SVAR projOutName = root:packages:twoP:examine:ProjOutName
	NVAR projMode = root:packages:twoP:examine:ProjMode
	if (projMode == 0)
		projOutName = curScan + "_MAX"
	else
		projOutName = curScan + "_AVG"
	endif
	SVAR filtOutName = root:packages:twoP:examine:filtOutName
	filtOutName	= curScan + "_f"
end


//**************************************** twoPexStacks_ListChans ************************************************************
// Lists channels for stacks, marking with checkmarks ones already displayed
// Last Modified: 2025/09/20 by Jamie Boyd
function/S twoPexStacks_ListChans()
	SVAR curScan = root:packages:twoP:examine:curScan
	SVAR/Z scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
	if (SVAR_EXISTS(scanStr))
		string chanList = StringByKey("imChanDesc", scanStr, "=", "\r")
		SVAR selChans = root:packages:twoP:examine:StacksSelChans
		variable iChan, nChans = itemsInList(chanList, ",")
		string aChan, outList = ""
		for (iChan =0; iChan < nChans; iChan += 1)
			aChan = stringfromlist (iChan, chanList, ",")
				if (FindListItem(aChan, selChans, ",") > -1)
					outList += "\\M1!"  +num2char(18)
				endif
				outList += aChan + ";"
		endfor
		return outList
	else
		return ""
	endif
end


//******************************************************************************************************
//------------------------------- Code for Making Projections --------------------------------------------
//******************************************************************************************************


//**************************************** twoPexStacks_ProjModeCheckProc **************************************************************
// sets global value for projection mode Max=0 or Avg=1 depending on radio button pressed
// also changes projection name to include MAX or AVG as appropriate
// last modified: 2026/12/15 by Jamie Boyd
Function twoPexStacks_ProjModeCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch( cba.eventCode )
		case 2: // mouse up
			SVAR curScan = root:Packages:twoP:examine:CurScan
			SVAR ProjOutName = root:Packages:twoP:examine:ProjOutName
			NVAR projMode = root:packages:twoP:examine:ProjMode
			if (cmpStr (cba.ctrlname, "StacksMaxCheck") == 0)
				projMode = 0
				checkbox StacksAvgCheck win=twoP_Controls, value = 0
				ProjOutName = curScan + "_MAX"
			elseif (cmpStr (cba.ctrlname, "StacksAvgCheck") == 0)
				projMode = 1
				checkbox StacksMaxCheck win=twoP_Controls, value = 0
				ProjOutName = curScan + "_AVG"
			endif
			break
		case -1: // control being killed
			break
	endswitch

	return 0
End


// ******************************* twoPexStacks_ChanPopMenuProc **********************************************
// sets channel to project or filter
// Last Modified: 2025/09/20 by Jamie Boyd
Function twoPexStacks_ChanPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR selChans =  root:Packages:twoP:examine:StacksSelChans
			if(FindListItem(pa.popStr, selChans, ",") > -1)  // removing a channel
				selChans = sortList(removeFromList(pa.popStr, selChans, ","), ",")
			else
				selChans = sortList(addlistItem(pa.popStr, selChans, ","), ",") // adding a channel
			endif
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End


//************************************* twoPstacks_ProjectImageProc *****************************************************************
// Makes either a Maximum Intensity Projection or an Average Intensity Projection over a range of frames for a 3D scan
// Last modified 2016/12/10 by Jamie Boyd - fixed bug in maximum projection - we were actually making a minimum projection
Function twoPstacks_ProjectImageProc(ba) : ButtonControl
	STRUCT wmbuttonAction &ba
	
	switch( ba.eventCode )
		case 2: // mouse up
	
			SVAR CurScan = root:Packages:twoP:examine:curScan
			SVAR infoString = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
			variable scanMode = NumberByKey("Mode", infoString, "=", "\r")
			if (!((scanMode == kTimeSeries) || (scanMode == kZseries)))
				doalert 0, "This function only works with a Time Series or a Z-stack."
				return 1
			endif
			// Check what to do
			SVAR projChans = root:Packages:twoP:examine:StacksSelChans
			if (cmpstr (projChans, "") ==0)
				doAlert 0, "First choose a channel to for which to make the projection."
				return 1
			endif
			string projChan, outWaveName
			variable iChan, nChans = itemsinlist(projChans, ",")
			NVAR startFrame = root:packages:twoP:examine:ProjStartFrame
			NVAR endFrame = root:packages:twoP:examine:ProjEndFrame
			SVAR outName = root:packages:twoP:examine:ProjOutName
			outName = cleanUpName (outName, 0)
			NVAR isMax = root:packages:twoP:examine:ProjMode // 0 = avg, 1=max
			// Check that first and last frames are within range
			variable numFrames = numberbykey ("NumFrames", infoString, "=", "\r")
			if (endFrame >= numFrames)
				endFrame = numFrames -1
			endif
			if (startFrame < 0)
				startFrame = 0
			endif
			if (startFrame >= EndFrame)
				doAlert 0, "Last Frame must be greater than First Frame."
				return 0
			endif
			// iterate through channels
			STRUCT WMPopupAction pa		// we use popupmenu struct to call twoPexStacks_DisplayProjectImProc
			pa.eventCode = 2
			for (iChan = 0; iChan < nChans; iChan +=1)
				projChan = stringFromList(iChan, projChans, ",")
				outWaveName = outName + "_" +  num2str(startFrame) + "_" +  num2str (endFrame) + "_" + projChan
				WAVE scanWave = $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + projChan
				// make a 2D image wave to hold results of project image
				make/o/y=(wavetype (scanWave))/n= ((dimsize (scanWave,0)), (dimsize (scanWave, 1))) $"root:twoP_Scans:" + curScan + ":" + outWaveName
				WAVE projWave =$"root:twoP_Scans:" + curScan + ":" + outWaveName
				SetScale/P x (dimOffset (scanWave, 0)), (dimDelta (scanWave, 0)), "m", projWave
				SetScale/P Y (dimOffset (scanWave, 1)), (dimDelta (scanWave, 1)), "m", projWave
				if (isMax)
					ProjectSpecFrames (scanWave, startFrame, endFrame, projwave, 0, 2, 1)
					note projWave "ProjType:Max\rstartFrame:" + num2str (startFrame) + "\r" + "endFrame:" + num2str (endFrame) + "\r"
				else
					ProjectSpecFrames (scanWave, startFrame, endFrame, projwave, 0, 2, 2)
					note projWave "ProjType:Avg\rstartFrame:" + num2str (startFrame) + "\r" + "endFrame:" + num2str (endFrame) + "\r"
				endif
				// display the new projection with twoPexStacks_DisplayProjectImProc
				pa.popStr = outWaveName
				twoPexStacks_DisplayProjectImProc (pa) 
			endfor
			break
	endSwitch
	return 0
end


//************************************* twoPexStacks_DisplayProjectImProc *****************************************************************
// Displays a projection Image from the current scan
// Last modified Jul 15 2010 by Jamie Boyd
Function twoPexStacks_DisplayProjectImProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			SVAR curScan = root:Packages:twoP:examine:curScan
			WAVE Projwave = $"root:twoP_Scans:" + curScan + ":" + pa.popstr
			display/N=$pa.popstr/k=1 as pa.popStr; appendimage Projwave
			ModifyGraph nticks=0,noLabel=2,  margin=1, height={Plan,1,left,bottom}
			break
	endswitch
	return 0
End


//************************************ twoPexStacks_SetDiffPopMenuProc ******************************************************************
// Sets a projection Image from the current scan for subtracting, or being subtracted from
// Last modified Jul 15 2010 by Jamie Boyd
Function twoPexStacks_SetDiffPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			string tstr = pa.ctrlname
			string diff = tstr [strlen (tstr)-1]
			SVAR diffStr = $"root:packages:twoP:examine:ProjDiff" + diff
			diffStr = pa.popStr
			break
	endswitch
	return 0
End


//************************************** twoPexStacks_ProjSubtracterProc ****************************************************************
// Subtracts one projection from another. Useful for seeing changes over time.
// now uses vlue-white-red colour table so increases are in red, decreases are in blue
// Last Modified 2026/12/15 by Jamie Boyd
Function twoPexStacks_ProjSubtracterProc(ba) : ButtonControl
	STRUCT wmbuttonAction &ba
	
	switch( ba.eventCode )
		case 2: // mouse up
			SVAR curScan = root:packages:twoP:examine:curScan
			SVAR ProjDiff1 = root:packages:twoP:examine:ProjDiff1
			WAVE/z Proj1 = $"root:twoP_Scans:" + curScan + ":" + ProjDiff1
			SVAR ProjDiff2= root:packages:twoP:examine:ProjDiff2
			WAVE/z Proj2 = $"root:twoP_Scans:" + curScan + ":" + ProjDiff2
			if (!((waveExists (proj1)) && (waveExists (proj2))))
				doAlert 0, "Waves for making a difference image could not be found."
				return 1
			endif
			// rediemsnion the Minuend projection to signed 16 bit integers. The Subtrahend can be left as unsigned
			redimension/w proj1
			Proj1 -= Proj2
			string temp = note (proj1)
			temp = ReplaceStringByKey("ProjType", temp, "Subtr", ":" , "\r")
			variable subStart = NumberByKey("startFrame", note (proj2) , ":" , "\r") 
			variable subEnd =  NumberByKey("endFrame", note (proj2) , ":" , "\r") 
			temp =ReplaceNumberByKey("subStartFrame", temp, subStart, ":" , "\r")
			temp =ReplaceNumberByKey("subEndFrame", temp, subEnd, ":" , "\r")
			note/K Proj1
			note Proj1, temp
			STRUCT WMPopupAction pa
			pa.eventCode = 2
			pa.popStr = nameofwave (Proj1)
			twoPexStacks_DisplayProjectImProc (pa)
			variable minmax
			wavestats/q Proj1
			minmax = abs(V_Min)
			minmax = max(minmax, V_max)
			ModifyImage $ProjDiff1 ctab= {-minmax,minmax,RedWhiteBlue,1}
			break
	endswitch
	return 0
End


//******************************************************************************************************
//------------------------------- Code for Filtering Stacks --------------------------------------------
//******************************************************************************************************



//*********************************** twoPexStacks_makeSymkernel *******************************************
// makes a 1D Gaussian kernel used for symetrical Gaussian kernel convolution
function/wave twoPexStacks_makeSymkernel(width)
	variable width
	if (mod (width, 2) ==0)
		width +=1
	endif
	make/FREE/o/s/n= (width) gWave
	setscale/I x -pi,pi, "m" gWave
	gWave = Gauss (x, 0, 1)
	variable sumVal =  sum (gwave)
	gwave /= sumVal
	return gwave
end


//*********************************** twoPexStacks_FilterButtonProc ***********************************************
//Filters each frame in a 3D image, or filters a single 2D image
// Last Modified 2026/12/14 by Jamie Boyd
Function twoPexStacks_FilterButtonProc(ba) : ButtonControl
	STRUCT WMbuttonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			SVAR selChans = root:Packages:twoP:examine:StacksSelChans
			SVAR curScan = root:packages:twoP:examine:curScan
			// input is always current scan, output may be current scan or specified by new
			string inPutFolder = "root:twoP_Scans:" + CurScan , outputScan, outPutFolder
			SVAR infoStr = $inPutFolder + ":" + CurScan + "_info"
			// read controls
			controlinfo /W= twoP_Controls FilterWidthPopUp
			variable width = str2num (S_value)
			controlinfo /W= twoP_Controls FilterTypePopUp
			string filterType = S_Value
			controlinfo/w=twoP_Controls FIltNewScanCheck
			variable isNewScan = V_Value
			// for iterating through waves for image channels or ePhys channels
			variable iChan, nChans
			string chanList, aChan
			// if not making a new scan, outPut folder is current scan to overwrite
			if (!(isNewScan))
				outputScan = curScan
				outPutFolder =  "root:twoP_scans:" + curScan
			else
				SVAR outputScanG = root:packages:twoP:examine:filtOutName // name of folder to make
				outputScan = CleanupName(outputScanG, 0)
				outPutFolder = "root:twoP_scans:" + outputScan
				if (cmpStr (outputScan, curScan) == 0)
					isNewScan = 0 // not a new scan after all
				else
					// make new folder, and copy info string, image waves not being filtered, and ePhys waves but not other waves
					newdatafolder/o $outPutFolder
					// info string
					String/G $outPutFolder + ":" + outputScan + "_info" = infoStr
					// copy image scans UNLESS they will be filtered
					chanList = stringbykey ("imChanDesc", infoStr, "=", "\r")
					nChans = itemsinlist (chanList, ",")
					for (iChan = 0; iChan < nChans; iChan += 1)
						aChan = stringFromList(iChan, chanList, ",")
						if (whichListItem(aChan, selChans, ",") == -1)
							WAVE imWave = $inPutFolder + ":" + curScan + "_" + aChan
							duplicate/o imWave $outPutFolder + ":" + outputScan + "_" + aChan
						endif
					endfor
					// copy any ePhys waves
					chanList = stringbykey ("ePhysChanDesc", infoStr, "=", "\r")
					nChans = itemsinlist (chanList, ",")
					for (iChan = 0; iChan < nChans; iChan += 1)
						aChan = stringFromList(iChan, chanList, ",")
						WAVE ePhysWave = $inPutFolder + ":" + curScan + "_" + aChan
						duplicate/o ePhysWave $outPutFolder + ":" + outputScan + "_" + aChan
					endfor
				endif
			endif
			// now do the filtering
			string outputPath
			nChans = itemsinList (selChans, ",")
			for (iChan = 0; iChan < nChans; iChan +=1)
				aChan = stringFromList (iChan, selChans, ",")
				WAVE inputWave = $inPutFolder + ":" + curScan + "_" + aChan
				outputPath = outputFolder + ":" + outputScan + "_" + aChan
				strswitch (filterType)
					case "Gaus":
						SymConvolveFrames (inputWave, outputPath, 0, twoPexStacks_makeSymkernel (width), 1)
						break
					case "Median":
						MedianFrames (inputWave, outputPath, width, 1)
						break
				endswitch
				// set scale
				WAVE outWave = $outputpath
				SetScale/P x,  (dimOffset(inputWave, 0)), (dimDelta (inputWave, 0)), "m", outwave
				SetScale/P y,  (dimOffset(inputWave, 1)), (dimDelta (inputWave, 1)), "m", outwave
				SetScale/P z,  (dimOffset(inputWave, 2)), (dimDelta (inputWave, 2)), "m", outwave
				Note outwave note (inputWave)
			endfor
			// update display
			if (isNewScan)  // select filtered scan as current scan
				STRUCT WMPopupAction pa
				pa.eventCode = 2
				pa.popStr = outputScan
				twoP_ScanPopMenuProc(pa)
			else
				// if current scan is timeseries or zseries, spoof a movie frame to update displayed frame to new filtered state
				variable mode = numberByKey("Mode", infoStr, "=", "\r")
				if ((mode == kTimeSeries) || (mode == kZseries))
					STRUCT WMSliderAction sa
					controlinfo /w= twoP_Controls FramePositionSlider
					sa.curval = V_Value
					sa.eventcode = 1
					sa.eventMod = 0
					twoP_MovieDisplayFrame(sa)
				endif
			endif
			break
	endswitch
end


//******************************************************************************************************
//------------------------------- Code for calling 3D slicer with a Z-series twoPhoton stack -------------------
//******************************************************************************************************


//******************************************************************************************************
// sets the string for the scan channel to use for Red, Green,or Blue channel
// last modified: 2026/12/25 by Jamie Boyd
Function twoPexStacks_RGBPopMenuProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			strswitch(pa.ctrlName)
				case "SlicerRedPopMenu":
					SVAR chanStr = root:Packages:twoP:examine:Slicer_RGB_RedChan
					break
				case "SlicerGreenPopMenu":
					SVAR chanStr = root:packages:twoP:examine:Slicer_RGB_greenChan
					break
				case "SlicerBluePopMenu":
					SVAR chanStr = root:packages:twoP:examine:Slicer_RGB_blueChan
					break
			endswitch
			chanStr = pa.popStr
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End


//************************************ twoPexStacks_3DslicerProc ******************************************************************
// calls 3D slicer procedure to make a graph with 3 subwindows, one for each projection axis, and to make a control panel
// last modified: 2026/12/15 by Jamie Boyd
Function twoPexStacks_3DslicerProc(ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			// Get name of the current scan wave
			SVAR CurScan = root:packages:twoP:Examine:CurScan
			// reference to info string of scan data
			SVAR scanStr = $"root:twoP_Scans:" + curScan + ":" + curScan + "_info"
			// read in scan mode and test for z-stack
			variable mode = numberbykey ("Mode", scanStr, "=", "\r")
			if (!(mode == kZSeries))
				doalert 0, "This function only works with a Z-stack."
				return 1
			endif
			//if RGB is selected, do RGB version
			controlinfo/w=twoP_controls SlicerRGBcheck
			if (V_value)
				SVAR redChan = root:Packages:twoP:examine:Slicer_RGB_RedChan
				SVAR greenChan = root:Packages:twoP:examine:Slicer_RGB_GreenChan
				SVAR blueChan = root:Packages:twoP:examine:Slicer_RGB_BlueChan
				ThreeDslicer_RGB(curScan, redChan, greenChan, blueChan)
			endif
			// do individual channels as regular grayscale slicer
			SVAR stackChans = root:packages:twoP:examine:StacksSelChans
			variable iChan, nChans = itemsinlist (stackChans, ",")
			string aChan
			for (ichan = 0; iChan < nChans; iChan +=1)
				aChan = StringFromList(iChan, stackChans, ",")
				WAVE theWave =  $"root:twoP_Scans:" + curScan + ":" + curScan + "_" + aChan
				ThreeDslicer(theWave)
			endfor
			break
	endswitch
	return 0
end

	


//************************************ ThreeDslicer_RGB ******************************************************************
// calls 3D slicer version for RGB images, where we have multiple channels from same scan in different colours
// last modified: 2026/12/16 by Jamie Boyd
Function ThreeDslicer_RGB(theScan, redChan, greenChan, blueChan)
	string theScan
	string redChan, greenChan, blueChan
	
	// Bring window to front; if it exists, no need to remake graph and globals
	string GraphName = theScan + "_3D" 
	doWindow/F $GraphName
	if (V_Flag)
		return 0
	endif	
	//Make a folder to hold data for this 3D
	if (!(datafolderexists ("root:packages:threeD:" + theScan)))
		if (!(datafolderExists("root:packages:threeD")))
			if (!(dataFolderExists("root:packages")))
				newdatafolder root:packages
			endif
			newDataFolder root:packages:threeD 
		endif
		newDataFolder $"root:packages:threeD:" + theScan
	endif
	// put path to folder in a string for less typing
	string path = "root:packages:threeD:" + theScan + ":"
	// variables for channel prescence
	Variable/G $path + "hasR" = 0
	NVAR hasR = $path + "hasR"
	Variable/G $path + "hasG" = 0
	NVAR hasG = $path + "hasG"
	Variable/G $path + "hasB" = 0
	NVAR hasB = $path + "hasB"
	// store references to needed waves in a wave reference wave
	make/o/WAVE/n=15 $path + "theWaves"
	WAVE/WAVE theWaves = $path + "theWaves"
	SetDimLabel 0,0, R, theWaves 	// 3D wave we get the red channel from
	SetDimLabel 0,1, G, theWaves	// 3D wave we get the green channel from
	SetDimLabel 0,2, B, theWaves	// 3D wave we get the blue channel from
	SetDimLabel 0,3, X, theWaves	// RGB wave we make for X projection on graph
	SetDimLabel 0,4, Y, theWaves	// RGB wave we make for Y projection on graph
	SetDimLabel 0,5, Z, theWaves	// RGB wave we make for Z projection on graph
	SetDimLabel 0,6, RX, theWaves	// 2D wave we make to get X slices and copy, scaled, to plane 0 on X RGB wave
	SetDimLabel 0,7, RY, theWaves	// 2D wave we make to get Y slices and copy, scaled, to plane 0 on Y RGB wave
	SetDimLabel 0,8, RZ, theWaves	// 2D wave we make to get Z slices and copy, scaled, to plane 0 on Z RGB wave
	SetDimLabel 0,9, GX, theWaves	// 2D wave we make to get X slices and copy, scaled, to plane 1 on X RGB wave
	SetDimLabel 0,10, GY, theWaves	// 2D wave we make to get Y slices and copy, scaled, to plane 1 on Y RGB wave
	SetDimLabel 0,11, GZ, theWaves	// 2D wave we make to get Z slices and copy, scaled, to plane 1 on Z RGB wave
	SetDimLabel 0,12, BX, theWaves	// 2D wave we make to get X slices and copy, scaled, to plane 2 on X RGB wave
	SetDimLabel 0,13, BY, theWaves	// 2D wave we make to get Y slices and copy, scaled, to plane 2 on Y RGB wave
	SetDimLabel 0,14, BZ, theWaves	// 2D wave we make to get Z slices and copy, scaled, to plane 2 on Z RGB wave
	// test for the waves for the provided channels
	Wave/Z redWave = $"root:twoP_Scans:" + theScan + ":" + theScan + "_" + redChan
	if(WaveExists(redWave))
		theWaves [%R] = redWave
		hasR = 1
	endif
	Wave/Z greenWave = $"root:twoP_Scans:" + theScan + ":" + theScan + "_" + greenChan
	if(WaveExists(greenWave))
		theWaves [%G] = greenWave
		hasG = 1
	endif
	Wave/Z blueWave = $"root:twoP_Scans:" + theScan + ":" + theScan + "_" + blueChan
	if(WaveExists(blueWave))
		theWaves [%B] = blueWave
		hasB = 1
	endif
	// get wave type, Scaling, and offsets. At least one of R,G, or B waves must exist.
	// and all waves must have same scaling and offsets, so any of R,G, or B wave will do
	if (hasR)
		WAVE theWave = theWaves [%R]
	elseif (hasG)
		WAVE theWave = theWaves [%G]
	elseif (hasB)
		WAVE theWave = theWaves [%B]
	else
		doAlert 0, "None of the channels for ThreeDslicer_RGB were valid."
		return 1
	endif
	variable/G $path + "theWaveType" = wavetype (theWave)
	NVAR theWaveType = $path + "theWaveType"
	variable/G $path + "xOffset" = dimoffset (theWave, 0)
	NVAR xOffset = $path + "xOffset"
	variable/G $path + "xScaling" = dimDelta (theWave, 0)
	NVAR xScaling = $path + "xScaling"
	variable/G $path + "xPix" = dimSize (theWave, 0)
	NVAR xPix = $path + "xPix"
	variable/G $path + "yOffset" = dimoffset (theWave, 1)
	NVAR yOffset = $path + "yOffset"
	variable/G $path + "yScaling" = dimDelta (theWave, 1)
	NVAR yScaling = $path + "yScaling"
	variable/G $path + "yPix" = dimSize (theWave, 1)
	NVAR yPix = $path + "yPix"
	variable/G $path + "zOffset" = dimoffset (theWave, 2)
	NVAR zOffset = $path + "zOffset" 
	variable/G $path + "zScaling" = abs (dimDelta (theWave, 2))
	NVAR zScaling = $path + "zScaling"
	variable/G $path + "zPix" = dimSize (theWave, 2)
	NVAR zPix = $path + "zPix"
	// variables for frame position sliders
	variable/G $path + "Xslider"
	variable/G $path + "YSlider"
	variable/G $path + "ZSlider"
	variable/G $path + "startP"	// start plane when making a projection, for any dimension
	// make waves for position displays 
	make/o  $path + "INFwave" = {-INF,INF}
	WAVE INFwave =  $path + "INFwave"
	setscale D 0,0, "m", INFwave
	make/o  $path + "xValWave" = {xOffset,xOffset}
	WAVE xValWave =  $path + "xValWave"
	setscale D 0,0, "m" xValWave
	make/o  $path + "yValWave" = {yOffset,yOffset}
	WAVE yValWave =  $path + "yValWave"
	setscale D 0,0, "m" yValWave
	make/o  $path + "zValWave" = {zOffset,zOffset}
	WAVE zValWave =  $path + "zValWave"
	setscale D 0,0, "m" zValWave
	// variables for frame position sliders
	variable/G $path + "Xslider"
	variable/G $path + "Xslider"
	variable/G $path + "YSlider"
	variable/G $path + "ZSlider"
	variable/G $path + "startP"	// start plane when making a projection	
	// make waves for position displays 
	make/o  $path + "INFwave" = {-INF,INF}
	WAVE INFwave =  $path + "INFwave"
	setscale D 0,0, "m", INFwave
	make/o  $path + "xValWave" = {xOffset, xOffset}
	WAVE xValWave =  $path + "xValWave"
	setscale D 0,0, "m" xValWave
	make/o  $path + "yValWave" = {yOffset, yOffset}
	WAVE yValWave =  $path + "yValWave"
	setscale D 0,0, "m" yValWave
	make/o  $path + "zValWave" = {zOffset, zOffset}
	WAVE zValWave =  $path + "zValWave"
	setscale D 0,0, "m" zValWave
	// make variables for first and last values for LUT for R, G, and B channels
	variable/G $path + "FirstRed"
	variable/G $path + "LastRed"
	NVAR firstRed = $path + "FirstRed"
	NVAR lastRed = $path + "LastRed"
	variable/G $path + "FirstGreen"
	variable/G $path + "LastGreen"
	NVAR firstGreen = $path + "FirstGreen"
	NVAR lastGreen = $path + "LastGreen"
	variable/G $path + "FirstBlue"
	variable/G $path + "LastBlue"
	NVAR firstBlue = $path + "FirstBlue"
	NVAR lastBlue = $path + "LastBlue"
	string/G $path + "LUTChan" = ""
	SVAR LUTCHan = $path + "LUTChan" 
	//Make X ,Y, Z RGB frame waves
	// X
	make/o/y=(theWaveType)/n= ((yPix), (zPix), 3) $path +  "Xslice"
	WAVE xWave = $path + "Xslice"
	theWaves [%X] = xWave
	SetScale/P x (yOffset),(yScaling),"m", theWaves [%X]
	SetScale/P y (zOffset),(zScaling),"m", theWaves [%X]
	// Y 
	make/o/y=(theWaveType)/n= ((xPix), (zPix), 3) $path + "Yslice"
	WAVE yWave = $path + "Yslice"
	theWaves [%Y] = yWave
	SetScale/P x (xOffset),(xScaling),"m", theWaves [%Y]
	SetScale/P y (zOffset),(zScaling),"m", theWaves [%Y]
	// Z 
	make/o/y=(theWaveType)/n= ((xPix), (yPix), 3) $path + "Zslice"
	WAVE zWave = $path + "Zslice"
	theWaves [%Z] = zWave
	SetScale/P x (xOffset),(xScaling),"m", theWaves [%Z]
	SetScale/P y (yOffset),(yScaling),"m", theWaves [%Z]
	// Red, Green, and Blue channels for X, Y, and Z
	// Red
	if (hasR)
		make/o/y=(theWaveType)/n= ((yPix), (zPix)) $path +  "RX"
		theWaves [%RX] = $path + "RX"
		make/o/y=(theWaveType)/n= ((xPix), (zPix)) $path + "RY"
		theWaves [%RY] =  $path + "RY"
		make/o/y=(theWaveType)/n= ((xPix), (yPix)) $path + "RZ"
		theWaves [%RZ] =  $path + "RZ"
		ProjectXSlice (theWaves [%R], theWaves [%RX], 0)
		ProjectYSlice (theWaves [%R], theWaves [%RY], 0)
		ProjectZSlice (theWaves [%R], theWaves [%RZ], 0)
		WaveStats/Q/M=1 theWaves [%R]
		firstRed = V_Min
		lastRed = V_Max
	else
		xWave [*] [*] [0] = 0
		yWave [*] [*] [0] = 0
		zWave [*] [*] [0] = 0
		firstRed = 0
		lastRed = 0
	endif
	if (hasG)
		make/o/y=(theWaveType)/n= ((yPix), (zPix)) $path +  "GX"
		theWaves [%GX] = $path + "GX"
		make/o/y=(theWaveType)/n= ((xPix), (zPix)) $path + "GY"
		theWaves [%GY] =  $path + "GY"
		make/o/y=(theWaveType)/n= ((xPix), (yPix)) $path + "GZ"
		theWaves [%GZ] =  $path + "GZ"
		ProjectXSlice (theWaves [%G], theWaves [%GX], 0)
		ProjectYSlice (theWaves [%G], theWaves [%GY], 0)
		ProjectZSlice (theWaves [%G], theWaves [%GZ], 0)
		WaveStats/Q/M=1 theWaves [%G]
		firstGreen = V_Min
		lastGreen = V_Max
	else
		xWave [*] [*] [1] = 0
		yWave [*] [*] [1] = 0
		zWave [*] [*] [1] = 0
		firstGreen = 0
		lastGreen = 0
	endif
	if (hasB)		
		make/o/y=(theWaveType)/n= ((yPix), (zPix)) $path +  "BX"
		theWaves [%BX] = $path + "BX"	
		make/o/y=(theWaveType)/n= ((xPix), (zPix)) $path + "BY"
		theWaves [%BY] =  $path + "BY"
		make/o/y=(theWaveType)/n= ((xPix), (yPix)) $path + "BZ"
		theWaves [%BZ] =  $path + "BZ"
		ProjectXSlice (theWaves [%B], theWaves [%BX], 0)
		ProjectYSlice (theWaves [%B], theWaves [%BY], 0)
		ProjectZSlice (theWaves [%B], theWaves [%BZ], 0)
		WaveStats/Q/M=1 theWaves [%B]
		firstBlue = V_Min
		lastBlue = V_Max
	else
		xWave [*] [*] [2] = 0
		yWave [*] [*] [2] = 0
		zWave [*] [*] [2] = 0
		firstBlue = 0
		lastBlue = 0
	endif
	// Make the graph with subwindows for each dimension view
	// open the graph
	display/k=1/N=$graphName/W=(0, 44, 800, 644) as "3D View: " + theScan
	// Put on the 3 graphs in subwindows
	//Xslice plotted y vs z
	Display/HOST=# INFwave vs yValwave
	ModifyGraph rgb(INFwave)=(0,65535, 0)
	appendtoGraph  zValwave vs INFwave
	ModifyGraph rgb(zValwave)=(0,0,65535)
	AppendImage theWaves[%X]
	ModifyGraph swapXY=1, margin=1, axThick=0,standoff=0
	SetAxis/A/R bottom
	Label bottom "\\U"
	Label left "\\U"
	ModifyGraph tlblRGB=(65535,65535,65535),alblRGB=(65535,65535,65535)
	ModifyGraph nticks=5,tlOffset=-30,lblMargin=20,noLabel=0
	RenameWindow #,GX
	SetActiveSubwindow ##
	// Y slice plotted z vs x
	Display/HOST=#  ZvalWave vs INFwave
	ModifyGraph rgb(ZvalWave)=(0, 0, 65535)
	appendtograph INFwave vs xValWave
	ModifyGraph rgb(INFwave)=(65535, 0,0)
	AppendImage theWaves[%Y]
	ModifyGraph margin=1, axThick=0, standoff=0
	Label bottom "\\U"
	Label left "\\U"
	ModifyGraph tlblRGB=(65535,65535,65535),alblRGB=(65535,65535,65535)
	ModifyGraph nticks=5,tlOffset=-30,lblMargin=20, noLabel=0
	RenameWindow #,GY
	SetActiveSubwindow ##
	// Z-slice - plotted Y vs X
	Display/HOST=#  yValWave vs INFwave
	ModifyGraph rgb(yValWave)=(0,65535, 0)
	appendtograph INFWave vs xValWave
	ModifyGraph rgb(INFWave)=(65535, 0,0)
	AppendImage theWaves[%Z]
	ModifyGraph margin=1, axThick=0,standoff=0
	ModifyGraph tlblRGB=(65535,65535,65535),alblRGB=(65535,65535,65535)
	ModifyGraph nticks=5,tlOffset=-30,lblMargin=20,noLabel=0
	RenameWindow #,GZ
	SetActiveSubwindow ##
	// make an external control panel specific to this 3D viewer
	NewPanel/k=2/HOST=#/EXT=1/W=(160, 0, 0, 250) as "Controls"  // will get default name P0
	// Draw text titles X,Y, and Z
	SetDrawLayer UserBack
	SetDrawEnv fsize= 20,fstyle= 1, textrgb= (65535,0,0)
	DrawText 23,25,"X"
	SetDrawEnv fsize= 20,fstyle= 1, textrgb= (0, 65535, 0)
	DrawText 77,25,"Y"
	SetDrawEnv fsize= 20,fstyle= 1, textrgb= (0, 0, 65535)
	DrawText 130,25,"Z"
	// SLiders for each axis
	Slider Xslider,pos={3,26},size={53,144},proc=ThreeDSlicer_RGB_SliderProc
	Slider Xslider,limits={0,(xPix - 1),1},variable=  $path + ":Xslider",thumbColor= (65535,0,0)
	Slider YSlider,pos={57,27},size={53,144},proc=ThreeDSlicer_RGB_SliderProc
	Slider YSlider,limits={0,(yPix -1),1},variable=  $path + ":Yslider",thumbColor= (0,65535,0)
	Slider ZSlider,pos={113,27},size={47,144},proc=ThreeDSlicer_RGB_SliderProc
	Slider ZSlider,limits={0,(zpix-1),1},variable= $path + ":Zslider",thumbColor= (1,0,65535)
	// Show/Hide axes
	CheckBox xAxisCheck,pos={8,177},size={42,16},proc=ThreeDSlicer_AxisCheckProc,title="Axis"
	CheckBox xAxisCheck,fSize=12,value= 1
	CheckBox yAxisCheck,pos={62,177},size={42,16},proc=ThreeDSlicer_AxisCheckProc,title="Axis"
	CheckBox yAxisCheck,fSize=12,value= 1
	CheckBox zAxisCheck,pos={115,177},size={42,16},proc=ThreeDSlicer_AxisCheckProc,title="Axis"
	CheckBox zAxisCheck,fSize=12,value= 1
	// Save Buttons
	Button XsaveButton,pos={7,195},size={44,20},proc=ThreeDSlicer_SaveButtonProc,title="save"
	Button XsaveButton,fSize=12
	Button YsaveButton,pos={61,195},size={44,20},proc=ThreeDSlicer_SaveButtonProc,title="save"
	Button YsaveButton,fSize=12
	Button ZsaveButton,pos={114,195},size={44,20},proc=ThreeDSlicer_SaveButtonProc,title="save"
	Button ZsaveButton,fSize=12
	// Export Buttons
	Button XexportButton,pos={7,218},size={44,20},proc=ThreeDSlicer_ExportButtonProc,title="export"
	Button XexportButton,fSize=12
	Button YexportButton,pos={61,218},size={44,20},proc=ThreeDSlicer_ExportButtonProc,title="export"
	Button YexportButton,fSize=12
	Button ZexportButton,pos={114,218},size={44,20},proc=ThreeDSlicer_ExportButtonProc,title="export"
	Button ZexportButton,fSize=12
	// control panel for LUT
	SetActiveSubwindow ##
	NewPanel/k=2/HOST=#/EXT=3/W=(0, 75, 370, 0) as "LUT"	// will get default name P1
	// popmenu to choose a colour channel
	string menuStr = "ThreeDslicer_RGB_ListChans (\"" + theScan + "\")"
	PopupMenu LUTchanMenu,pos={4.00,9.00},size={52.00,20.00},bodyWidth=52,proc=ThreeDslicer_RGB_LUTchanProc
	PopupMenu LUTchanMenu,title="LUT",fSize=12,mode=0,value=#menuStr
	// title box to show current colour selection
	TitleBox LUTchanTitle,pos={63.00,9.00},size={24.00,17.00},fSize=14,frame=0
	TitleBox LUTchanTitle,fStyle=1,variable=LUTchan
	// min-max slider to scrunch LUT
	MinMaxSlider_make ("", theScan + "_slider", 3, 34, 336, 1, ((2^12)-2), 7, 0, "threeDslicer_RGB_LUTSliderAction", 3)
	// adjust subwindows to default size
	threeDslicer_Resize (graphName, 160, 125, 1160, 925)
	// set hook function for window resizing, etc.
	SetWindow $graphName hook (Hook3D)= threeDslicer_Hook, hookevents = 0
	ThreeDslicer_RGB_Show(theScan, 7) // update all dimension
	return 1
end

	
//************************************ ThreeDSlicer_RGB_SliderProc **********************************************************
// runs the sliders for slice position for each axis
// last modified: 2026/12/17 by Jamie Boyd
Function ThreeDSlicer_RGB_SliderProc(sa) : SliderControl
	STRUCT WMSliderAction &sa

	if ((sa.eventCode & 1) || (sa.eventCode & 2) || (sa.eventCode & 4)) // value set or mouse up
		string theScan = removeEnding (stringfromlist(0,  sa.win, "#"), "_3D")
		string thePath = "root:packages:threeD:" + theScan + ":"
		WAVE/WAVE theWaves = $thePath + "theWaves"
		NVAR hasR =  $thePath + "hasR"
		NVAR hasG = $thePath + "hasG"
		NVAR hasB = $thePath + "hasB"
		// slider for each dimension
		variable startP, endP
		if (cmpStr(sa.ctrlName, "Xslider") == 0)
			if (hasR)
				ProjectXSlice(theWaves[%R], theWaves[%RX], sa.curval)
			endif
			if (hasG)
				ProjectXSlice(theWaves[%G], theWaves[%GX], sa.curval)
			endif
			if (hasB)
				ProjectXSlice(theWaves[%B], theWaves[%BX], sa.curval)
			endif
			ThreeDslicer_RGB_Show(theScan, 1)
			NVAR offset = $thePath + "xOffset"
			NVAR scaling = $thePath + "xScaling"
			WAVE valWave= $thePath + "xValWave"
			ValWave = offset + sa.curVal * scaling
			if (sa.eventMod & 2)
				NVAR startPset = $thePath + "startP"
				if (sa.eventCode & 2)
					startPset = sa.curval
				elseif (sa.eventCode & 4)
					startP = min (startPset, sa.curVal)
					endP = max (startPset, sa.curVal)
					if (hasR)
						ProjectSpecFrames (theWaves[%R], startP, endP, theWaves[%RX], 0, 0, 1)
					endif
					if (hasG)
						ProjectSpecFrames (theWaves[%G], startP, endP, theWaves[%GX], 0, 0, 1)
					endif
					if (hasB)
						ProjectSpecFrames (theWaves[%B], startP, endP, theWaves[%BX], 0, 0, 1)
					endif
				endif
				ThreeDslicer_RGB_Show(theScan, 1)
			endif
		elseif(cmpStr(sa.ctrlName, "Yslider") == 0)
			if (hasR)
				ProjectYSlice  (theWaves[%R], theWaves[%RY], sa.curval)
			endif
			if (hasG)
				ProjectYSlice  (theWaves[%G], theWaves[%GY], sa.curval)
			endif
			if (hasB)
				ProjectYSlice  (theWaves[%B], theWaves[%BY], sa.curval)
			endif
			ThreeDslicer_RGB_Show(theScan, 2)
			NVAR offset = $thePath + "yOffset"
			NVAR scaling = $thePath + "yScaling"
			WAVE valWave= $thePath + "yValWave"
			ValWave = offset + sa.curVal * scaling
			if (sa.eventMod & 2)
				NVAR startPset = $thePath + "startP"
				if (sa.eventCode & 2)
					startPset = sa.curval
				elseif (sa.eventCode & 4)
					startP = min (startPset, sa.curVal)
					endP = max (startPset, sa.curVal)
					if (hasR)
						ProjectSpecFrames (theWaves[%R], startP, endP, theWaves[%RY], 0, 1, 1)
					endif
					if (hasG)
						ProjectSpecFrames (theWaves[%G], startP, endP, theWaves[%GY], 0, 1, 1)
					endif
					if (hasB)
						ProjectSpecFrames (theWaves[%B], startP, endP, theWaves[%BY], 0, 1, 1)
					endif
					ThreeDslicer_RGB_Show(theScan, 2)
				endif
			endif
		elseif (cmpStr (sa.ctrlName, "Zslider") == 0)
			if (hasR)
				ProjectZSlice(theWaves[%R], theWaves[%RZ], sa.curval)
			endif
			if (hasG)
				ProjectZSlice(theWaves[%G], theWaves[%GZ], sa.curval)
			endif
			if (hasB)
				ProjectZSlice(theWaves[%B], theWaves[%BZ], sa.curval)
			endif
			ThreeDslicer_RGB_Show(theScan, 4)
			NVAR offset = $thePath + "zOffset"
			NVAR scaling = $thePath + "zScaling"
			WAVE valWave= $thePath + "zValWave"
			ValWave = offset + sa.curVal * scaling
			if (sa.eventMod & 2)
				NVAR startPset = $thePath + "startP"
				if (sa.eventCode & 2)
					startPset = sa.curval
				elseif (sa.eventCode & 4)
					startP = min (startPset, sa.curVal)
					endP = max (startPset, sa.curVal)
					if (hasR)
						ProjectSpecFrames (theWaves[%R], startP, endP, theWaves[%RZ], 0, 2, 1)
					endif
					if (hasG)
						ProjectSpecFrames (theWaves[%G], startP, endP, theWaves[%GZ], 0, 2, 1)
					endif
					if (hasB)
						ProjectSpecFrames (theWaves[%B], startP, endP, theWaves[%BZ], 0, 2, 1)
					endif
					ThreeDslicer_RGB_Show(theScan, 4)
				endif
			endif
		endif
	endif
end


// ************************** ThreeDslicer_RGB_ListDisplayedChans **************************************************
// Lists RGB channels displayed in subwindows
// Last Modified 2026/12/17 by Jamie Boyd
Function/s ThreeDslicer_RGB_ListChans (theScan)
	string theScan
	
	String chanList = ""
	string pathStr = "root:packages:threeD:" + theScan + ":"
	NVAR hasR = $pathStr + "hasR"
	if (hasR)
		chanList += "Red;"
	endif
	NVAR hasG = $pathStr + "hasG"
	if (hasG)
		chanList += "Green;"
	endif
	NVAR hasB = $pathStr + "hasB"
	if (hasB)
		chanList += "Blue;"
	endif
	return chanList
end

//************************************ ThreeDslicer_RGB_LUTchanProc **********************************************************
// changes LUT chan global and sets position of slider to first last colors of selected color
// last modified: 2026/12/17 by Jamie Boyd
Function ThreeDslicer_RGB_LUTchanProc(pa) : PopupMenuControl
	STRUCT WMPopupAction &pa

	switch( pa.eventCode )
		case 2: // mouse up
			string theScan = RemoveEnding(stringFromList (0, pa.win, "#"), "_3D")
			string pathStr = "root:packages:threeD:" + theScan + ":"
			SVAR LUTChan = $pathStr + "LUTChan"
			LUTChan = pa.popStr
			if (cmpStr (LUTChan, "Red") ==0)
				NVAR first = $pathStr + "firstRed"
				NVAR last =  $pathStr + "lastRed"
			elseif (cmpStr (LUTChan, "Green") ==0)
				NVAR first = $pathStr + "firstGreen"
				NVAR last =  $pathStr + "lastGreen"
			elseif (cmpStr (LUTChan, "Blue") ==0)
				NVAR first = $pathStr + "firstBlue"
				NVAR last =  $pathStr + "lastBlue"
			endif
			String theSlider = theScan + "_slider"
			MinMaxSlider_Manual(pa.win, theSlider, kLeftThumb, first, skipUpdate=1)
			MinMaxSlider_Manual(pa.win, theSlider, kRightThumb, last, skipUpdate=1)
			break
		case -1: // control being killed
			break
	endswitch

	return 0
End

//************************************ ThreeDslicer_RGB_LUTSliderAction **********************************************************
// sets variables for first amd last colors and
// Changes image scaling for selected color channel based on thumb positions in slider
// using ThreeDslicer_RGB_Show
// last modified: 2026/12/17 by Jamie Boyd
function ThreeDslicer_RGB_LUTSliderAction (ctrlName, leftThumb, rightThumb, event, thumb, eventMod)
	string ctrlName			// name of the slider control that called this function
	variable leftThumb		// value left thumb is pointing to
	variable rightThumb	// value right thumb is pointing to
	variable event			// type of event (mouse up/down or thumb moved)
	variable thumb			// 1 if a left thumb was just moved or 2 for a right thumb
	variable eventMod		// from s.eventMod, bit 1 for shift and bit 2 for option key pressed are most useful
	
	string theScan = removeEnding (ctrlName, "_slider")
	string thePath = "root:Packages:threeD:" + theScan + ":"
	string GraphName = theScan + "_3D" 
	SVAR LUTCHan = $thePath + "LUTChan"
	if (CmpStr(LUTCHan, "Red") ==0)
		NVAR first =  $thePath + "firstRed"
		NVAR last =  $thePath + "lastRed"
	elseif (CmpStr(LUTCHan, "Green") ==0)
		NVAR first =  $thePath + "firstGreen"
		NVAR last =  $thePath + "lastGreen"
	elseif (CmpStr (LUTCHan, "Blue") == 0)
		NVAR first =  $thePath + "firstBlue"
		NVAR last =  $thePath + "lastBlue"
	endif
	first = leftThumb
	last = rightThumb
	ThreeDslicer_RGB_Show(theScan, 7)
end


//************************************ ThreeDslicer_RGB_Show **********************************************************
// Changes image scaling for selected color channel based on first and last values
// last modified: 2026/12/17 by Jamie Boyd
function ThreeDslicer_RGB_Show(theScan, selDims)
	string theScan
	variable selDims	// bit wise dimensions, 1=x, 2=y, 4=z
	
	string thePath = "root:Packages:threeD:" + theScan + ":"
	WAVE/WAVE theWaves = $thePath + "theWaves"
	NVAR hasR =  $thePath + "hasR"
	NVAR hasG =  $thePath + "hasG"
	NVAR hasB = $thePath + "hasB"
	
	if (hasR)
		NVAR firstRed = $thePath + "FirstRed"
		NVAR lastRed = $thePath + "LastRed"
		variable redSlope = 65536/(lastRed - firstRed)
	endif
	if (hasG)
		NVAR firstGreen = $thePath + "FirstGreen"
		NVAR lastGreen = $thePath + "LastGreen"
		variable greenSlope = 65536/(lastGreen - firstGreen)
	endif
	if (hasB)
		NVAR firstBlue = $thePath + "FirstBlue"
		NVAR lastBlue = $thePath + "LastBlue"
		variable blueSlope = 65536/(lastBlue - firstBlue)
	endif
	
	if (selDims & 1) // doing X slice
		WAVE theRGB= theWaves[%X]
		WAVE theSlice = theWaves[%RX]
		if (hasR)
			theRGB [*] [*] [0] = min (65535, max (0, (theSlice[p][q] - firstRed)) * redSlope)
		endif
		if (hasG)
			theRGB [*] [*] [1] = min (65535, max (0, (theSlice[p][q] - firstGreen)) * greenSlope)
		endif
		if (hasB)
			theRGB [*] [*] [2] = min (65535, max (0, (theSlice[p][q] - firstBlue)) * blueSlope)
		endif
	endif
	if (selDims & 2) // doing Y slice
		WAVE theRGB= theWaves[%Y]
		WAVE theSlice = theWaves[%RY]
		if (hasR)
			theRGB [*] [*] [0] =min (65535, max(0, (theSlice[p][q] - firstRed)) * redSlope)
		endif
		if (hasG)
			theRGB [*] [*] [1] = min (65535, max (0, (theSlice[p][q] - firstGreen)) * greenSlope)
		endif
		if (hasB)
			theRGB [*] [*] [2] = min (65535, max (0, (theSlice[p][q] - firstBlue)) * blueSlope)
		endif
	endif
	if(selDims & 4) // doing Z slice
		WAVE theRGB= theWaves[%Z]
		WAVE theSlice = theWaves[%RZ]
		if (hasR)
			theRGB [*] [*] [0] = min (65535, max (0, (theSlice[p][q] - firstRed)) * redSlope)
		endif
		if (hasG)
			theRGB [*] [*] [1] = min (65535, max (0, (theSlice[p][q] - firstGreen)) * greenSlope)
		endif
		if (hasB)
			theRGB [*] [*] [2] = min (65535, max (0, (theSlice[p][q] - firstBlue)) * blueSlope)
		endif
	endif
end





// **************************************************************************************
// makes a 2D Gaussian kernel
// not used in this code because we do filtering with a symmetrical 1D gaussian
function/wave twoPexStacks_make2DKernel (width)
	variable width
	if (mod (width, 2) ==0)
		width +=1
	endif
	make/FREE/o/s/n= (width, width) gWave
	setscale/I x -pi,pi, "m" gWave
	setscale/I y -pi, pi, "m" gWave
	gWave = Gauss (x, 0, 1, y, 0, 1)
	variable sumVal =  sum (gwave)
	gwave /= sumVal
	return gwave
end



//******************************************************************************************************
// Hybrid-median filters each frame in a 3D image, or filters a single 2D image
// not used  now, will maybe write XOP version of the hybrid median
// Last Modified Jul 15 by Jamie Boyd
Function twoPexStacks_HybridMedian (theWave, passes, outWave)
	Wave thewave
	variable passes
	wave outwave
	
	if (waveDims (theWave)== 3)
		variable ii, zsize =  dimsize (thewave, 2)
		for (ii =0; ii < zsize; ii += 1)
			ImageTransform/o /P = (ii) getPlane theWave
			WAVE M_ImagePlane
			ImageFilter  /P=(passes) hybridmedian  M_ImagePlane
			WAVE M_HybridMedian
			ImageTransform/P= (ii)/D = M_HybridMedian setPlane outwave
		endfor
	elseif (WaveDims (theWave) ==2)
		if (cmpStr (getwavesdatafolder(theWave,2), getwavesdatafolder(outWave,2)) ==0)
			ImageFilter/o/P=(passes) hybridmedian theWave
		else
			outWave = theWave
			ImageFilter/o/P=(passes) hybridmedian  outwave
		endif
	endif
end