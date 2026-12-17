#pragma TextEncoding = "UTF-8"
#pragma rtGlobals=3				// Use modern global access method and strict wave access
#pragma DefaultTab={3,20,4}		// Set default tab width in Igor Pro 9 and later
#pragma version = 2.1  			// Last Modified: 2026/12/16 by Jamie Boyd.
#pragma IgorVersion = 7			// Not sure about this. Perhaps some Igor 9isms have slipped in

#include "GUIPList"				// used for listing datafolders to save a frame

// **************************************** twoP_threeD ****************************************************
// ------------------ Part of twoPhoton - Scanning Laser Microscopy with Igor Pro and NI-DAQmx --------------
// ----------------------------------------------------------------------------------------------------------
// --------- Makes a viewer for showing slices in the X, Y, and Z planes for any 3D image stack  -----------
// **********************************************************************************************************


// Although part of twoPhoton, this code does not depend on any other twoPhoton Igor code nor does it depend on
// any twoPhoton meta data or data folder structure. so it is useful to have it in its own file that can be used
// standalone. Although you still need the twoPhoton XOP. Also the GUIPList utility function.



//************************************* ThreeDslicer **************************************************************
// initializes the packages folder and creates the 3 subwindow graph for a 3D slicer
// Last modified 2026/12/16 by Jamie Boyd
function ThreeDslicer(theWave)
	wave theWave		// either a single wave for mono, or the red wave for RGB
	
	// Bring window to the front; if it exists, no need to remake graph and globals
	string theWaveName = nameofWave (theWave)
	string GraphName = theWaveName + "_3D" 
	doWindow/F $GraphName
	if (V_Flag)
		return 0
	endif	
	//Make a folder to hold data for this 3D
	if (!(datafolderexists ("root:packages:threeD:" + theWaveName)))
		if (!(datafolderExists("root:packages:threeD")))
			if (!(dataFolderExists("root:packages")))
				newdatafolder root:packages
			endif
			newDataFolder root:packages:threeD 
		endif
		newDataFolder $"root:packages:threeD:" + theWaveName
	endif
	// put path to folder in a string for less typing
	string path = "root:packages:threeD:" + theWaveName + ":"
	// store wave name with full path in a string
	string/G $path + "theWave" = getwavesdataFolder(theWave, 2)
	// get wave type, Scaling, and offsets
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
	// variables for sliders
	variable/G $path + "Xslider"
	variable/G $path + "YSlider"
	variable/G $path + "ZSlider"
	variable/G $path + "startP"	// start plane when making a projection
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
	//Make X ,Y,Z frame waves
	make/o/y=(theWaveType)/n= ((yPix), (zPix)) $path +  "Xslice"
	WAVE XSlice =  $path + "Xslice"
	SetScale/P x (yOffset),(yScaling),"m", XSlice
	SetScale/P y (zOffset),(zScaling),"m", XSlice
	ProjectXSlice (theWave, XSlice, 0)
	make/o/y=(theWaveType)/n= ((xPix), (zPix)) $path + "Yslice"
	WAVE YSlice =  $path + "Yslice"
	SetScale/P x (xOffset),(xScaling),"m", YSlice
	SetScale/P y (zOffset),(zScaling),"m", YSlice
	ProjectYSlice (theWave, YSlice, 0)
	make/o/y=(theWaveType)/n= ((xPix), (yPix)) $path + "Zslice"
	WAVE ZSlice = $path + "Zslice"
	SetScale/P x (xOffset),(xScaling),"m", zSlice
	SetScale/P y (yOffset),(yScaling),"m", zSlice
	ProjectZSlice (theWave, zSlice, 0)
	// Make the graph with subwindows for each view
	// open the graph
	display/k=1/N=$graphName/W=(0, 44, 800, 644) as "3D View: " + theWaveName
	// Put on the 3 graphs in subwindows
	//Xslice plotted y vs z
	Display/HOST=# INFwave vs yValwave
	ModifyGraph rgb(INFwave)=(0,65535, 0)
	appendtoGraph  zValwave vs INFwave
	ModifyGraph rgb(zValwave)=(0,0,65535)
	AppendImage xSlice
	//ModifyImage $nameofwave(xSlice)  ctab= {FirstLUTColor,LastLutColor,$CTableStr,inVert}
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
	AppendImage YSlice
	//ModifyImage $nameofwave (YSlice)  ctab= {FirstLUTColor,LastLutColor,$CTableStr,inVert}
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
	AppendImage zslice
	//ModifyImage $nameofwave (zSlice)  ctab= {FirstLUTColor,LastLutColor,$CTableStr,inVert}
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
	// SLiders for each
	Slider Xslider,pos={3,26},size={53,144},proc=ThreeDSlicer_3DSliderProc
	Slider Xslider,limits={0,(xPix - 1),1},variable=  $path + ":Xslider",thumbColor= (65535,0,0)
	Slider YSlider,pos={57,27},size={53,144},proc=ThreeDSlicer_3DSliderProc
	Slider YSlider,limits={0,(yPix -1),1},variable=  $path + ":Yslider",thumbColor= (0,65535,0)
	Slider ZSlider,pos={113,27},size={47,144},proc=ThreeDSlicer_3DSliderProc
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
	// control panel for LUT slider
	SetActiveSubwindow ##
	NewPanel/k=2/HOST=#/EXT=3/W=(0, 40, 370, 0) as "LUT"	// will get default name P1
	MinMaxSlider_make ("", theWaveName + "_slider", 3, 4, 336, 1, ((2^12)-2), 7, 0, "threeDslicer_LUTSliderAction", 3)
	// adjust subwindows to default size
	threeDslicer_Resize (graphName, 160, 125, 1160, 925)
	// set hook function for window resizing, etc.
	SetWindow $graphName hook (Hook3D)= threeDslicer_Hook, hookevents = 0
	
	return 1
end


//************************************* threeDslicer_Resize **************************************************************
// resizes the 3D viewer to fit in allotted space, within constraints of proportional scaling
// last modified 2026/12/14 by Jamie Boyd
Function threeDslicer_Resize (graphName, left, top, right, bottom)
	string graphName
	variable  left, top, right, bottom
	
	string theWaveName = removeEnding(graphName, "_3D")
	string path = "root:packages:threeD:" + theWaveName + ":"
	WAVE theWave = $path + theWaveName
	// get wave type, Scaling, and offsets
	NVAR theWaveType = $path + "theWaveType"
	NVAR xOffset = $path + "xOffset"
	NVAR xScaling = $path + "xScaling"
	NVAR xPix = $path + "xPix"
	NVAR yOffset = $path + "yOffset"
	NVAR yScaling = $path + "yScaling"
	NVAR yPix = $path + "yPix"
	NVAR zOffset = $path + "zOffset" 
	NVAR zScaling = $path + "zScaling"
	NVAR zPix = $path + "zPix"
	// width and height of resized panel
	variable WinWidth = right - left 
	variable WinHeight = bottom - top
	//calculate height and width and multiplier to fit in the box
	variable Pixwidth = xPix * xScaling + zPix * zScaling
	variable Pixheight =  yPix * yScaling +  zPix * zScaling
	variable mult = min (WinWidth/Pixwidth, WinHeight/Pixheight)
	// Move main window
	variable pleft = left, ptop = top
	variable pright = left + pixWidth * mult, pBottom = top + pixHeight * mult
	movewindow/w=$GraphName pleft, ptop, pright, pbottom
	// variables for moving subwindows
	string CommandStr
	variable gLeft, gRight, gTop, gBottom
	string SubWinName
	//Xslice
	GLeft =0
	gright = zPix * zScaling * mult
	gtop =  zPix * zScaling * mult
	gBottom = gtop + yPix * yScaling * mult
	subwinName = graphName + "#GX"
	sprintf CommandStr "MoveSubWindow/W=%s, fnum = (%d, %d, %d, %d)", subwinName, gLeft, gTop, gRight, gBottom
	Execute CommandStr
	//Yslice
	gleft = zPix * zScaling * mult
	gright = gleft + xPix * xScaling * mult
	gtop = 0
	gbottom = zPix * zScaling * mult
	subwinName = graphName + "#GY"
	sprintf CommandStr "MoveSubWindow/W=%s, fnum = (%d, %d, %d, %d)", subwinName, gLeft, gTop, gRight, gBottom
	Execute CommandStr
	// Z-slice
	gLeft = zPix * zScaling * mult
	gright = gleft + xPix * xScaling * mult
	gtop = zPix * zScaling * mult 
	gbottom = gtop + yPix * yScaling * mult
	subwinName = graphName + "#GZ"
	sprintf CommandStr "MoveSubWindow/W=%s, fnum = (%d, %d, %d, %d)", subwinName, gLeft, gTop, gRight, gBottom
	Execute CommandStr
end


//****************************************** threeDslicer_Hook ************************************************************
// Hook function for the main graph. Resizes subwindows when the graph window is resized.
// last modified 2026/12/15 by Jamie Boyd
Function threeDslicer_Hook (s)
	STRUCT WMWinHookStruct &s

	Variable hookResult = 0
	switch (s.eventCode)
		case 2:  // kill - we need to kill datafolder in the queue because graph is not closed yet
			Execute/P/Q/Z "KillDataFolder root:packages:threeD:" + removeending (s.winName, "_3D")
			hookresult = 1
			break
		case 6:  // resize
			GetWindow $s.winName wsize
			threeDSlicer_Resize(s.winName, V_left, V_top,  V_right, V_bottom)
			hookResult = 1
			break
	endswitch
	return hookResult
end


//*************************************** ThreeDSlicer_3DSliderProc ***************************************************************
// runs the sliders for selecting a slice from the 3D image, in X, Y, or Z dimension
// last modified 2026/12/16 by Jamie Boyd
Function ThreeDSlicer_3DSliderProc(sa) : SliderControl
	STRUCT WMSliderAction &sa

	if ((sa.eventCode & 1) || (sa.eventCode & 2) || (sa.eventCode & 4)) // value set or mouse up
		variable curval = sa.curval
		string theWaveName = removeEnding (stringfromlist(0,  sa.win, "#"), "_3D")
		string thePath = "root:packages:threeD:" + theWaveName + ":"
		SVAR wavePath = $thePath + "theWave"
		WAVE theWave = $wavePath
		// slider for each dimension, name starts with X, Y, or Z
		variable startP, endP
		if (cmpStr(sa.ctrlName, "Xslider") == 0)
			WAVE sliceWave = $thePath + "Xslice"
			ProjectXSlice  (theWave, sliceWave, sa.curval)
			NVAR offset = $thePath + "xOffset"
			NVAR scaling = $thePath + "xScaling"
			WAVE valWave= $thePath + "xValWave"
			ValWave = offset + curVal * scaling
			if (sa.eventMod & 2)
				NVAR startPset = $thePath + "startP"
				if (sa.eventCode & 2)
					startPset = sa.curval
				elseif (sa.eventCode & 4)
					startP = min (startPset, sa.curVal)
					endP = max (startPset, sa.curVal)
					ProjectSpecFrames (theWave, startP, endP, sliceWave, 0, 0, 1)
				endif
			endif
		elseif (cmpStr(sa.ctrlName, "Yslider") == 0)
			WAVE sliceWave = $thePath + "Yslice"
			ProjectYSlice  (theWave, sliceWave, sa.curval)
			NVAR offset = $thePath + "yOffset"
			NVAR scaling = $thePath + "yScaling"
			WAVE valWave= $thePath + "yValWave"
			ValWave = offset + curVal * scaling
			if (sa.eventMod & 2)
				NVAR startPset = $thePath + "startP"
				if (sa.eventCode & 2)
					startPset = sa.curval
				elseif (sa.eventCode & 4)
					startP = min (startPset, sa.curVal)
					endP = max (startPset, sa.curVal)
					ProjectSpecFrames (theWave, startP, endP, sliceWave, 0, 1, 1)
				endif
			endif
		elseif (cmpStr(sa.ctrlName, "Zslider") == 0)
			WAVE sliceWave = $thePath + "Zslice"
			ProjectZSlice  (theWave, sliceWave, sa.curval)
			NVAR offset = $thePath + "zOffset"
			NVAR scaling = $thePath + "zScaling"
			WAVE valWave= $thePath + "zValWave"
			ValWave = offset + curVal * scaling
			if (sa.eventMod & 2)
				NVAR startPset = $thePath + "startP"
				if (sa.eventCode & 2)
					startPset = sa.curval
				elseif (sa.eventCode & 4)
					startP = min (startPset, sa.curVal)
					endP = max (startPset, sa.curVal)
					ProjectSpecFrames (theWave, startP, endP, sliceWave, 0, 2, 1)
				endif
			endif
		endif
	endif
end


//************************************ ThreeDslicer_LUTSliderAction ******************************************************************
// CHanges the lookup table for the selected dimension slice (X, Y, or Z)
// Last modified 2026/12/16 by Jamie Boyd
function ThreeDslicer_LUTSliderAction (ctrlName, leftThumb, rightThumb, event, thumb, eventMod)
	string ctrlName			// name of the slider control that called this function
	variable leftThumb		// value left thumb is pointing to
	variable rightThumb	// value right thumb is pointing to
	variable event			// type of event(thumb up or thumb moved
	variable thumb			// 1 if a left thumb was just moved or 2 for a right thumb
	variable eventMod		// from s.eventMod, bit 1 for shift and bit 2 for option key pressed are most useful
	
	string theWaveName = removeEnding (ctrlName, "_slider")
	string thePath = "root:Packages:threeD:" + theWaveName + ":"
	string GraphName = theWaveName + "_3D" 

	WAVE xSLice = $thePath + "xSlice"
	WAVE ySLice = $thePath + "ySlice"
	WAVE Slice = $thePath + "zSlice"
	
	ModifyImage/w=$graphName + "#GX" xSLice ctab= {leftThumb, rightThumb, Grays, 0}
	ModifyImage/w=$graphName + "#GY" ySLice ctab= {leftThumb, rightThumb, Grays, 0}
	ModifyImage/w=$graphName + "#GZ" zSLice ctab= {leftThumb, rightThumb, Grays, 0}
end


//*************************************** ThreeDSlicer_AxisCheckProc ***************************************************************
// adds or removes the axes for the subwindows
// last modified 2026/12/14 by Jamie Boyd
Function ThreeDSlicer_AxisCheckProc(cba) : CheckBoxControl
	STRUCT WMCheckboxAction &cba

	switch(cba.eventCode)
		case 2: // mouse up
			variable noLabel
			if (cba.checked)
				noLabel = 0
			else
				noLabel = 2
			endif
			string subGraphName
			if (cmpStr (cba.ctrlName, "xAxisCheck") == 0)
				subGraphName = stringfromlist (0, cba.win, "#") + "#GX"
				ModifyGraph/w=$subGraphName noLabel = noLabel
			elseif (cmpStr (cba.ctrlName, "yAxisCheck") == 0)
				subGraphName = stringfromlist (0, cba.win, "#") + "#GY"
				ModifyGraph/w=$subGraphName noLabel = noLabel
			elseif (cmpStr (cba.ctrlName, "zAxisCheck") == 0)
				subGraphName = stringfromlist (0, cba.win, "#") + "#GZ"
				ModifyGraph/w=$subGraphName noLabel = noLabel
			endif
			break
	endswitch

	return 0
End


//************************************ ThreeDSlicer_SaveButtonProc ******************************************************************
// Saves the currently displayed slice X, Y, or Z in a datafolder of user's choosing
// Last modified 2026/12/16 by Jamie Boyd
Function ThreeDSlicer_SaveButtonProc (ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			string theWaveName = RemoveEnding (stringFromList(0, ba.win, "#"), "_3D")
			string thePath = "root:packages:threeD:" + theWaveName + ":"
			string saveName
			string sliceStr
			strswitch (ba.ctrlName)
				case "XsaveButton":
					WAVE Slice =  $thePath + "Xslice"
					saveName = theWaveName + "_X_Slice"
					sliceStr = "Save the X Slice"
					break
				case "YsaveButton":
					WAVE Slice = $thePath + "Yslice"
					saveName = theWaveName + "_Y_Slice"
					sliceStr = "Save the Y Slice"
					break
				case "ZsaveButton":
					WAVE Slice = $thePath + "Zslice"
					saveName = theWaveName + "_Z_Slice"
					sliceStr = "Save the Z Slice"
					break
			endswitch
			SVAR/Z saveFolderG = $thePath + "saveFolder"
			if (!(SVAR_Exists(saveFolderG)))
				string/G $thePath + "saveFolder" = GetDataFolder(1)
				SVAR saveFolderG = $thePath + "saveFolder"
				saveFolderG =  GetDataFolder(1)
			endif
			string folderList = saveFolderG + ";\\M1-;" + RemoveFromList(saveFolderG, GuipListObjs("root:", 4, "*", 7, ""))
			string saveFolder = saveFolderG
			Prompt saveFolder, "Put saved slice in this folder", popup, folderList
			Prompt saveName, "Use this name for saved slice"
			DoPrompt /HELP="Saves currently displayed slice to a datafolder" sliceStr, saveFolder, saveName
			if (V_Flag)
				return 0
			endif
			saveFolderG = saveFolder
			if (!(waveexists ($saveFolder + saveName)))
				duplicate Slice $saveFolder + saveName
			else
				doalert 1, "Wave \"" + saveName + "\" already exists in the folder \"" + saveFolder + "\". Overwrite it?"
				if (V_Flag)
					duplicate/o Slice $saveFolder + saveName
				endif
			endif
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End

//************************************ ThreeDSlicer_ExportButtonProc ******************************************************************
// Export the currently displayed slice X, Y, or Z in a directory of user's choosing
// Last modified 2026/12/14 by Jamie Boyd
Function ThreeDSlicer_ExportButtonProc (ba) : ButtonControl
	STRUCT WMButtonAction &ba

	switch( ba.eventCode )
		case 2: // mouse up
			string theWaveName = RemoveEnding (stringFromList(0, ba.win, "#"), "_3D")
			string thePath = "root:packages:threeD:" + theWaveName + ":"
			string saveName
			strswitch (ba.ctrlName)
				case "XexportButton":
					WAVE Slice =  $thePath + "Xslice"
					saveName = theWaveName + "_X_Slice"
					break
				case "YexportButton":
					WAVE Slice = $thePath + "Yslice"
					saveName = theWaveName + "_Y_SLice"
					break
				case "ZexportButton":
					WAVE Slice = $thePath + "Zslice"
					saveName = theWaveName + "_Z_Slice"
					break
			endswitch
			// we make an Igor Path just for saving slices
			PathInfo SliceExportPath
			if ((!(V_Flag)) || (ba.eventmod & 2))// V_Flag is set if path does not exist
				NewPath/O/Q/M="Select a Folder in which to store Slice" SliceExportPath
				if (V_flag)	// V_flag is set to 0 if newpath is successful
					return 0
				endif
			endif
			// save as 8 bit tiff - works for both mono as well as 3-plane RGB images
			imagesave/I/DS=8/T="TIFF"/P=SliceExportPath Slice as saveName
			break
		case -1: // control being killed
			break
	endswitch
	return 0
End
