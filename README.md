# Interneurons-CGC
Code for Complementary control of contrast adaptation by somatostatin- and parvalbumin-positive interneurons in mouse primary auditory cortex

This code requires MATLAB 2024a or later to run.

Full data available at: DOI: 10.5061/dryad.4mw6m90tk
- Place data.zip in Behavior
- - Place _data.zip in LFP and CSD
  - - Place _full_data.zip and _results.zip in LN fitting

CGC-gonogo:
 - code for running the GO/NO-GO task (requires psychtoolbox)
 - to run, use gonogoCGC
   - inputs: gonogoCGC(mouse ID, task ID eg, booth parameters file, hilo or lohi condition, optional note)
   - eg: gonogoCGC('OZ001', [-1 0 1], 'booth1_params.txt', 'hilo')


Behavior:
 - to run, run generate_behavior_figures


 - data:
   - file format: MOUSEID_YYMMDDHHmm_sessionType.mat
   - tt: information about each trial
	- column 1: target level (0 = noise)
	- column 2: target timing
	- column 3: noise pattern
	- column 4 (if exist): trial early aborted
   - resp: mouse licked during response window
   - level: target level
   - params: session parameters
	- baseNoiseD: length of initial contrast
	- freqs: frequencies included in DRCs (Hz)
	- mu: mean dB SPL of DRC
	- sd: half-width of uniform distribution of dB in DRCs
	- contrastCondition: hilo = high to low; lohi = low to high
	- chordDuration: length of DRC chords (s)
	- respD: length of response window (s)
	- noiseD: timing of targets from stimulus start
	- offsetP: relative probability of a target at each timepoint
	- targetDBshift: how many dB the target frequencies are increased by
	- target: frequencies that were included in the target
	- dbP: relative probability of each target level (as in targetDBshift)


LN fitting:
 - to run, run contrast_inhibition_figures
 - to fit LN models to raw spiking data, run fit_nonlinearity_and_strf
 - to run LN model fitting simulation, run LN_fitting_simulation
 - to run neurometric target discriminability simulation, run dPrime_baseline_simulation


 - data:
   - file format: MOUSEID_YYYY-MM-DD_HH-mm-SS_CLUSTERID_CLUSTERID_single/multiunit.mat
	- s: session information
	   - chanMap: channel mapping information (channel order, depth)
	   - block: session stimulus info
	- u: unit information
	   - spikes: spike timing in each block, relative to first event onset
   - file name: LNfits_final.mat
	- lnResults: results struct
	   - STRF: STRFs calculated for each unit. STRF{1} = opto off, STRF{2} = opto on
	   - Params: parameters of the LN model fit. Params{1,:} = opto off, Params{2,:} = opto on, Params{:,1} = low contrast, Params{:,2} = high contrast


LFP and CSD:
 - to extract LFPs from raw data, run currentSourceDensity_analysis
 - to visualize LFP and CSD, run CSD_visualization
 - read_oephys was adapted from the Open Ephys MATLAB Toolbox (see License)
