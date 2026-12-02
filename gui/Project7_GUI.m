function fig = Project7_GUI()
% PROJECT7_GUI Interactive Graphical User Interface for Project 7 Digital Communication System.
%
% Features:
%   - Audio input selection: Synthetic audio, WAV file picker, Microphone recording.
%   - Parameter configuration: PCM bit depth (3, 4, 8 bits), mu=255, SNR (0 to 10 dB).
%   - Simulation actions: Single-run execution, full 0-10 dB BER Monte Carlo sweep.
%   - Visualizations: Audio waveforms, QPSK constellation, BER vs SNR curves, DM/ADM.
%   - Audio playback: Listen to original vs received/reconstructed audio.
%   - Export: Export audio to WAV, and BER sweep results to CSV.
%
% Syntax:
%   fig = Project7_GUI()
%
% Dependencies:
%   MATLAB base functions only (uifigure, uiaxes, uibutton, etc. No toolboxes).

    % Add paths
    projectRoot = fileparts(fileparts(mfilename('fullpath')));
    if isempty(projectRoot)
        projectRoot = pwd;
    end
    addpath(genpath(fullfile(projectRoot, 'src')));

    guiState = struct('fs', 8000, 'duration', 2, 'mu', 255, ...
                      'lastResults', [], 'lastSweepResults', []);

    ink = [0.10 0.17 0.27];
    muted = [0.29 0.36 0.46];
    canvas = [0.94 0.96 0.98];
    white = [1 1 1];
    accent = [0.08 0.34 0.67];
    teal = [0.00 0.44 0.40];

    fig = uifigure('Name', 'Dijital haberleşme laboratuvarı', ...
                   'Position', [75 60 1160 740], 'Color', canvas);

    mainGrid = uigridlayout(fig, [3 2]);
    mainGrid.RowHeight = {65, '1x', 36};
    mainGrid.ColumnWidth = {326, '1x'};
    mainGrid.Padding = [16 12 16 12];
    mainGrid.RowSpacing = 10;
    mainGrid.ColumnSpacing = 14;
    mainGrid.BackgroundColor = canvas;

    header = uigridlayout(mainGrid, [2 1]);
    header.Layout.Row = 1;
    header.Layout.Column = [1 2];
    header.RowHeight = {33, 20};
    header.Padding = [12 5 12 5];
    header.RowSpacing = 0;
    header.BackgroundColor = ink;
    uilabel(header, 'Text', 'Dijital haberleşme laboratuvarı', ...
            'FontSize', 23, 'FontWeight', 'bold', 'FontColor', white);
    uilabel(header, 'Text', 'Ses iletimi  /  PCM · SECDED · QPSK', ...
            'FontColor', [0.76 0.84 0.93], 'FontSize', 12);

    ctrlGrid = uigridlayout(mainGrid, [14 1]);
    ctrlGrid.Layout.Row = 2;
    ctrlGrid.Layout.Column = 1;
    ctrlGrid.RowHeight = {24, 30, 30, 30, 20, 30, 22, 33, 38, 32, 24, 32, 32, '1x'};
    ctrlGrid.Scrollable = 'on';
    ctrlGrid.Padding = [14 11 14 11];
    ctrlGrid.RowSpacing = 6;
    ctrlGrid.BackgroundColor = white;

    uilabel(ctrlGrid, 'Text', 'Ses kaynağı', 'FontSize', 16, 'FontWeight', 'bold', 'FontColor', ink);
    sourceDropdown = uidropdown(ctrlGrid, ...
        'Items', {'Örnek ses', 'WAV dosyası', 'Mikrofon (2 sn)'}, ...
        'ItemsData', {'synthetic', 'wav', 'mic'}, 'Value', 'synthetic', ...
        'ValueChangedFcn', @onSourceChanged);
    fileGrid = uigridlayout(ctrlGrid, [1 2]);
    fileGrid.ColumnWidth = {'1x', 82};
    fileGrid.Padding = [0 0 0 0];
    pathField = uieditfield(fileGrid, 'text', 'Placeholder', '/klasör/ses.wav', ...
        'Tooltip', 'WAV dosyasının tam yolunu yapıştırabilirsin.', 'Enable', 'off');
    browseButton = uibutton(fileGrid, 'Text', 'WAV seç…', 'ButtonPushedFcn', @onBrowseWav);
    sourceHint = uilabel(ctrlGrid, 'Text', 'Hazır örnek sinyal kullanılır.', ...
        'FontColor', muted, 'WordWrap', 'on');

    uilabel(ctrlGrid, 'Text', 'Ses çözünürlüğü (PCM)', 'FontWeight', 'bold', 'FontColor', ink);
    pcmDropdown = uidropdown(ctrlGrid, 'Items', {'8 bit · 256 seviye', '4 bit · 16 seviye', ...
        '3 bit · 8 seviye'}, 'ItemsData', [8 4 3], 'Value', 8);
    snrLabel = uilabel(ctrlGrid, 'Text', 'Kanal SNR: 6.0 dB (Es/N₀)', ...
        'FontWeight', 'bold', 'FontColor', ink, ...
        'Tooltip', 'Düşük SNR daha gürültülü kanal demektir.');
    snrSlider = uislider(ctrlGrid, 'Limits', [0 10], 'Value', 6, 'MajorTicks', 0:2:10, ...
        'MinorTicks', 0:10, 'ValueChangedFcn', @onSnrChanged);

    % 4. Simulation Action Buttons
    btnRunSingle = uibutton(ctrlGrid, 'push', 'Text', 'Simülasyonu başlat', ...
                            'FontWeight', 'bold', 'BackgroundColor', accent, ...
                            'FontColor', [1 1 1], 'ButtonPushedFcn', @onRunSingle);

    btnRunSweep = uibutton(ctrlGrid, 'push', 'Text', '0–10 dB hata oranı taraması', ...
                           'FontWeight', 'bold', 'BackgroundColor', teal, ...
                           'FontColor', [1 1 1], 'ButtonPushedFcn', @onRunSweep);

    uilabel(ctrlGrid, 'Text', 'Dinle ve kaydet', 'FontSize', 16, ...
        'FontWeight', 'bold', 'FontColor', ink);
    % 5. Audio Playback Buttons
    playGrid = uigridlayout(ctrlGrid, [1 2]);
    playGrid.Padding = [0 0 0 0];
    btnPlayOrig = uibutton(playGrid, 'push', 'Text', 'Girişi dinle', ...
                           'ButtonPushedFcn', @onPlayOrig, 'Enable', 'off');
    btnPlayRec = uibutton(playGrid, 'push', 'Text', 'Alınan sesi dinle', ...
                          'ButtonPushedFcn', @onPlayRec, 'Enable', 'off');

    % 6. Export Options
    exportGrid = uigridlayout(ctrlGrid, [1 2]);
    exportGrid.Padding = [0 0 0 0];
    btnExportAudio = uibutton(exportGrid, 'push', 'Text', 'Alınan sesi kaydet', ...
                             'ButtonPushedFcn', @onExportAudio, 'Enable', 'off');
    btnExportCsv = uibutton(exportGrid, 'push', 'Text', 'BER tablosunu kaydet', ...
                           'ButtonPushedFcn', @onExportCsv, 'Enable', 'off');

    resultGrid = uigridlayout(mainGrid, [3 1]);
    resultGrid.Layout.Row = 2;
    resultGrid.Layout.Column = 2;
    resultGrid.RowHeight = {22, 102, '1x'};
    resultGrid.Padding = [0 0 0 0];
    resultGrid.RowSpacing = 7;
    resultGrid.BackgroundColor = canvas;
    resultLabel = uilabel(resultGrid, 'FontWeight', 'bold', 'FontColor', ink);

    metricsGrid = uigridlayout(resultGrid, [3 2]);
    metricsGrid.RowHeight = {25, 25, 25};
    metricsGrid.Padding = [12 6 12 6];
    metricsGrid.RowSpacing = 3;
    metricsGrid.BackgroundColor = white;
    lblInput = uilabel(metricsGrid);
    lblSQNR = uilabel(metricsGrid, 'FontWeight', 'bold', 'Tooltip', 'Geri gelen sesin girişe yakınlığı. Yüksek değer daha iyi.');
    lblCodedBER = uilabel(metricsGrid);
    lblInfoBER = uilabel(metricsGrid, 'FontWeight', 'bold', 'Tooltip', 'Hata düzeltmeden sonra yanlış kalan bilgi bitlerinin oranı.');
    lblCorrected = uilabel(metricsGrid);
    lblUncorr = uilabel(metricsGrid);

    statusLabel = uilabel(mainGrid, 'Text', 'Hazır', 'FontWeight', 'bold', ...
                          'FontColor', ink, 'BackgroundColor', white, 'WordWrap', 'on');
    statusLabel.Layout.Row = 3;
    statusLabel.Layout.Column = [1 2];

    vizPanel = uitabgroup(resultGrid);

    % Tab 1: Waveforms
    tabWaveforms = uitab(vizPanel, 'Title', 'Ses dalgaları');
    gridWaveforms = uigridlayout(tabWaveforms, [1 1]);
    axWaveforms = uiaxes(gridWaveforms);
    title(axWaveforms, 'Ses sinyalleri · ilk 50 ms');
    xlabel(axWaveforms, 'Zaman (ms)');
    ylabel(axWaveforms, 'Normalize genlik');
    grid(axWaveforms, 'on');

    % Tab 2: QPSK Constellation
    tabConst = uitab(vizPanel, 'Title', 'QPSK noktaları');
    gridConst = uigridlayout(tabConst, [1 1]);
    axConst = uiaxes(gridConst);
    title(axConst, 'Gray kodlu QPSK noktaları');
    xlabel(axConst, 'Eş faz (I)');
    ylabel(axConst, 'Dik faz (Q)');
    grid(axConst, 'on');
    axis(axConst, 'equal');
    xlim(axConst, [-2 2]); ylim(axConst, [-2 2]);

    % Tab 3: BER vs SNR
    tabBER = uitab(vizPanel, 'Title', 'Hata oranı (BER)');
    gridBER = uigridlayout(tabBER, [1 1]);
    axBER = uiaxes(gridBER);
    title(axBER, 'Grafik için 0–10 dB taramasını başlat');
    xlabel(axBER, 'Kanal SNR (Es/N₀, dB)');
    ylabel(axBER, 'Bit hata oranı (BER)');
    grid(axBER, 'on');

    % Tab 4: DM vs ADM
    tabDM = uitab(vizPanel, 'Title', 'DM / ADM');
    gridDM = uigridlayout(tabDM, [2 1]);
    axDM1 = uiaxes(gridDM);
    title(axDM1, 'Sinyal takibi');
    xlabel(axDM1, 'Zaman (ms)'); ylabel(axDM1, 'Genlik');
    grid(axDM1, 'on');

    axDM2 = uiaxes(gridDM);
    title(axDM2, 'Sinyal takip hatası');
    xlabel(axDM2, 'Zaman (ms)'); ylabel(axDM2, 'Error');
    grid(axDM2, 'on');

    % Initialize with a fast synthetic smoke test
    try
        onRunSingle([], []);
    catch
        % Safe fallback if headless
    end

    %% ================= CALLBACK IMPLEMENTATIONS =================

    function onSourceChanged(~, ~)
        pathField.Enable = strcmp(sourceDropdown.Value, 'wav');
        switch sourceDropdown.Value
            case 'wav'
                sourceHint.Text = 'Dosya yolunu yaz veya WAV seç düğmesini kullan.';
            case 'mic'
                sourceHint.Text = 'Başlatınca iki saniye boyunca konuş.';
            otherwise
                sourceHint.Text = 'Hazır örnek sinyal kullanılır.';
        end
    end

    function onBrowseWav(~, ~)
        sourceDropdown.Value = 'wav';
        onSourceChanged([], []);
        drawnow;
        startFolder = fullfile(projectRoot, 'data', 'input');
        if isfile(pathField.Value)
            startFolder = pathField.Value;
        end
        try
            [fileName, folder] = uigetfile({'*.wav;*.WAV', 'WAV ses dosyaları'}, ...
                                          'WAV dosyası seç', startFolder);
            if ~isequal(fileName, 0)
                pathField.Value = fullfile(folder, fileName);
                statusLabel.Text = ['Seçilen dosya: ' fileName];
            end
        catch ME
            statusLabel.Text = ['Dosya seçici açılamadı. Dosya yolunu yazabilirsin. ' ME.message];
        end
    end

    function onSnrChanged(src, ~)
        snrLabel.Text = sprintf('Kanal SNR: %.1f dB (Es/N₀)', src.Value);
    end

    function onRunSingle(~, ~)
        source = sourceDropdown.Value;
        if strcmp(source, 'wav')
            source = strtrim(pathField.Value);
            [~, ~, extension] = fileparts(source);
            if ~isfile(source) || ~strcmpi(extension, '.wav')
                statusLabel.Text = 'Önce geçerli bir WAV dosyası seç veya tam yolunu yaz.';
                return;
            end
        end
        setControlsEnabled(false);
        if strcmp(source, 'mic')
            statusLabel.Text = 'Mikrofon kaydı başladı. Şimdi konuş.';
        else
            statusLabel.Text = 'Simülasyon çalışıyor…';
        end
        drawnow;

        try
            cfg = struct();
            cfg.source = source;
            cfg.fsTarget = guiState.fs;
            cfg.durationSec = guiState.duration;
            cfg.pcmBits = pcmDropdown.Value;
            cfg.mu = guiState.mu;
            cfg.snrDB = round(snrSlider.Value, 1);
            cfg.snrDefinition = 'EsN0';
            cfg.seed = 42;

            res = run_full_system(cfg);
            guiState.lastResults = res;

            if strcmp(sourceDropdown.Value, 'wav')
                [~, name, ext] = fileparts(source);
                sourceName = [name ext];
            else
                sourceName = sourceDropdown.Items{strcmp(sourceDropdown.ItemsData, source)};
            end
            if strcmp(res.audioMeta.sourceType, 'synthetic_fallback')
                sourceName = 'Örnek ses (mikrofon açılamadı)';
            end
            resultLabel.Text = sprintf('Son çalışma  ·  %s  ·  %d bit  ·  %.1f dB', ...
                                       sourceName, cfg.pcmBits, cfg.snrDB);

            % Update Metrics
            lblInput.Text = sprintf('Giriş: %d örnek · %d Hz', length(res.audioIn), res.fs);
            lblSQNR.Text = sprintf('Uçtan uca SQNR: %.2f dB', res.sqnrEndToEnd);
            lblCodedBER.Text = sprintf('Düzeltme öncesi BER: %.3f%% (%d hata)', 100 * res.berCodedBits, res.errCodedBits);
            lblInfoBER.Text = sprintf('Düzeltme sonrası BER: %.3f%% (%d hata)', 100 * res.berInfoBits, res.errInfoBits);
            lblCorrected.Text = sprintf('Düzeltilen: %d blok', res.decodeStats.singleErrorCorrected);
            lblUncorr.Text = sprintf('Düzeltilemeyen: %d blok', res.decodeStats.doubleErrorDetected);

            % Update Waveform plot
            cla(axWaveforms);
            nPlot = min(400, length(res.audioIn));
            tMs = (0:nPlot-1)' / res.fs * 1000;
            plot(axWaveforms, tMs, res.audioIn(1:nPlot), 'b-', 'LineWidth', 1.8, 'DisplayName', 'Giriş sesi');
            hold(axWaveforms, 'on');
            stairs(axWaveforms, tMs, res.pcmQuantizedAudio(1:nPlot), 'g--', 'LineWidth', 1.2, 'DisplayName', 'PCM sonrası');
            plot(axWaveforms, tMs, res.reconstructedAudio(1:nPlot), 'r:', 'LineWidth', 1.5, 'DisplayName', 'Alınan ses');
            hold(axWaveforms, 'off');
            legend(axWaveforms, 'Location', 'northeast');
            xlabel(axWaveforms, 'Zaman (ms)');
            ylabel(axWaveforms, 'Normalize genlik');
            grid(axWaveforms, 'on');
            title(axWaveforms, sprintf('İlk 50 ms · %d bit PCM · %.1f dB SNR · %.2f dB SQNR', ...
                  cfg.pcmBits, cfg.snrDB, res.sqnrEndToEnd));

            % Update Constellation plot
            cla(axConst);
            numConstPlot = min(2000, length(res.rxSymbols));
            scatter(axConst, real(res.rxSymbols(1:numConstPlot)), imag(res.rxSymbols(1:numConstPlot)), ...
                    15, [0.3 0.6 0.9], 'filled', 'DisplayName', sprintf('Alınan noktalar (%.1f dB)', cfg.snrDB));
            hold(axConst, 'on');
            constIdeal = [(1+1j)/sqrt(2), (-1+1j)/sqrt(2), (-1-1j)/sqrt(2), (1-1j)/sqrt(2)];
            scatter(axConst, real(constIdeal), imag(constIdeal), 100, 'r', 'filled', 'MarkerEdgeColor', 'k', ...
                    'LineWidth', 1.5, 'DisplayName', 'İdeal noktalar');
            xline(axConst, 0, 'k--', 'Alpha', 0.5);
            yline(axConst, 0, 'k--', 'Alpha', 0.5);
            hold(axConst, 'off');
            legend(axConst, 'Location', 'northeast');
            xlabel(axConst, 'Eş faz (I)');
            ylabel(axConst, 'Dik faz (Q)');
            grid(axConst, 'on');
            axis(axConst, 'equal');
            title(axConst, sprintf('Alınan QPSK noktaları · SNR %.1f dB', cfg.snrDB));

            % Update DM vs ADM Tab
            updateDmTab(res.audioIn(1:min(1000, length(res.audioIn))));

            % Enable Playback & Export
            vizPanel.SelectedTab = tabWaveforms;
            btnPlayOrig.Enable = 'on';
            btnPlayRec.Enable = 'on';
            btnExportAudio.Enable = 'on';

            if strcmp(res.audioMeta.sourceType, 'synthetic_fallback')
                statusLabel.Text = 'Mikrofon açılamadı. Örnek ses kullanıldı.';
            else
                statusLabel.Text = 'Simülasyon tamamlandı. Giriş ile alınan sesi karşılaştırabilirsin.';
            end
        catch ME
            statusLabel.Text = ['Simülasyon hatası: ' ME.message];
            uialert(fig, ME.message, 'Simülasyon tamamlanamadı');
        end
        setControlsEnabled(true);
    end

    function updateDmTab(subAudio)
        delta = 0.03;
        [~, dmRec, ~] = dm_encoder(subAudio, delta, 0);
        [~, admRec, ~] = adm_encoder(subAudio, delta, 0.005, 0.20, 0, 1.6, 0.6);

        tMs = (0:length(subAudio)-1)' / guiState.fs * 1000;
        nSub = min(300, length(subAudio));

        cla(axDM1);
        plot(axDM1, tMs(1:nSub), subAudio(1:nSub), 'k-', 'LineWidth', 2, 'DisplayName', 'Giriş');
        hold(axDM1, 'on');
        plot(axDM1, tMs(1:nSub), dmRec(1:nSub), 'r--', 'LineWidth', 1.2, 'DisplayName', 'Sabit adımlı DM');
        plot(axDM1, tMs(1:nSub), admRec(1:nSub), 'b-', 'LineWidth', 1.2, 'DisplayName', 'Uyarlamalı DM');
        hold(axDM1, 'off');
        legend(axDM1, 'Location', 'northeast');
        title(axDM1, 'Sinyal takibi');
        xlabel(axDM1, 'Zaman (ms)');
        ylabel(axDM1, 'Genlik');
        grid(axDM1, 'on');

        cla(axDM2);
        plot(axDM2, tMs(1:nSub), subAudio(1:nSub) - dmRec(1:nSub), 'r--', 'LineWidth', 1.2, 'DisplayName', 'DM hatası');
        hold(axDM2, 'on');
        plot(axDM2, tMs(1:nSub), subAudio(1:nSub) - admRec(1:nSub), 'b-', 'LineWidth', 1.2, 'DisplayName', 'ADM hatası');
        hold(axDM2, 'off');
        legend(axDM2, 'Location', 'northeast');
        title(axDM2, 'Sinyal takip hatası');
        xlabel(axDM2, 'Zaman (ms)');
        ylabel(axDM2, 'Hata');
        grid(axDM2, 'on');
    end

    function onRunSweep(~, ~)
        setControlsEnabled(false);
        statusLabel.Text = '0–10 dB aralığında bit hataları ölçülüyor…';
        drawnow;

        try
            simCfg = struct();
            simCfg.snrRange = 0:1:10;
            simCfg.snrDefinition = 'EsN0';
            simCfg.numBitsPerSNR = 50000; % 50k bits per point for snappy GUI response
            simCfg.seed = 2026;
            simCfg.verbose = false;

            sweep = ber_simulation(simCfg);
            guiState.lastSweepResults = sweep;

            % Plot BER curves on axBER
            cla(axBER);
            pCoded = sweep.berCodedBits;
            pInfo = sweep.berInfoBits;
            pUnc = sweep.berUncoded;
            pTheo = sweep.berTheoretical;

            floorV = 1e-6;
            pCoded(pCoded == 0) = floorV;
            pInfo(pInfo == 0) = floorV;
            pUnc(pUnc == 0) = floorV;

            semilogy(axBER, sweep.snrRange, pCoded, 'b-s', 'LineWidth', 1.8, 'MarkerSize', 7, ...
                     'DisplayName', 'Düzeltme öncesi');
            hold(axBER, 'on');
            semilogy(axBER, sweep.snrRange, pInfo, 'r-o', 'LineWidth', 2.0, 'MarkerSize', 7, ...
                     'DisplayName', 'SECDED sonrası');
            semilogy(axBER, sweep.snrRange, pUnc, 'k--^', 'LineWidth', 1.4, 'MarkerSize', 6, ...
                     'DisplayName', 'Kodlamasız QPSK');
            semilogy(axBER, sweep.snrRange, pTheo, 'm:', 'LineWidth', 2.0, ...
                     'DisplayName', 'Kuramsal QPSK');
            hold(axBER, 'off');
            legend(axBER, 'Location', 'southwest');
            xlabel(axBER, 'Kanal SNR (Es/N₀, dB)');
            ylabel(axBER, 'Bit hata oranı (BER)');
            grid(axBER, 'on');
            set(axBER, 'YScale', 'log');
            ylim(axBER, [5e-7 1.0]);
            title(axBER, 'Gürültüye göre bit hata oranı');

            btnExportCsv.Enable = 'on';
            vizPanel.SelectedTab = tabBER;
            statusLabel.Text = 'BER taraması tamamlandı. Sonuçları CSV olarak kaydedebilirsin.';
        catch ME
            statusLabel.Text = ['BER taraması hatası: ' ME.message];
            uialert(fig, ME.message, 'BER taraması tamamlanamadı');
        end
        setControlsEnabled(true);
    end

    function onPlayOrig(~, ~)
        if ~isempty(guiState.lastResults)
            res = guiState.lastResults;
            if isfield(res.audioMeta, 'microphoneRecording')
                sound(res.audioMeta.microphoneRecording, res.audioMeta.originalFs);
            else
                sound(res.audioIn, res.fs);
            end
            statusLabel.Text = 'Giriş sesi çalıyor…';
        end
    end

    function onPlayRec(~, ~)
        if ~isempty(guiState.lastResults)
            sound(guiState.lastResults.reconstructedAudio, guiState.lastResults.fs);
            statusLabel.Text = 'Alınan ses çalıyor…';
        end
    end

    function onExportAudio(~, ~)
        if isempty(guiState.lastResults), return; end
        outFolder = fullfile(projectRoot, 'data', 'output');
        if ~exist(outFolder, 'dir'), mkdir(outFolder); end
        fPath = fullfile(outFolder, sprintf('gui_audio_%dbit_snr%.1fdB.wav', ...
                                           guiState.lastResults.config.pcmBits, guiState.lastResults.config.snrDB));
        try
            audiowrite(fPath, guiState.lastResults.reconstructedAudio, guiState.lastResults.fs);
            statusLabel.Text = ['Ses kaydedildi: ' fPath];
            uialert(fig, ['Alınan ses şu konuma kaydedildi: ' fPath], 'Ses kaydedildi');
        catch ME
            uialert(fig, ME.message, 'Kaydetme hatası');
        end
    end

    function onExportCsv(~, ~)
        outFolder = fullfile(projectRoot, 'results', 'tables');
        if ~exist(outFolder, 'dir'), mkdir(outFolder); end
        csvOut = fullfile(outFolder, 'gui_sweep_results.csv');
        if ~isempty(guiState.lastSweepResults)
            s = guiState.lastSweepResults;
            fid = fopen(csvOut, 'w');
            if fid ~= -1
                fprintf(fid, 'SNR_dB,Coded_BER,Info_BER,Uncoded_BER,Theoretical_BER\n');
                for k = 1:length(s.snrRange)
                    fprintf(fid, '%.1f,%.6e,%.6e,%.6e,%.6e\n', ...
                            s.snrRange(k), s.berCodedBits(k), s.berInfoBits(k), s.berUncoded(k), s.berTheoretical(k));
                end
                fclose(fid);
                statusLabel.Text = ['BER tablosu kaydedildi: ' csvOut];
                uialert(fig, ['Tarama sonuçları şu konuma kaydedildi: ' csvOut], 'BER tablosu kaydedildi');
            end
        else
            statusLabel.Text = 'CSV kaydetmek için önce BER taramasını çalıştır.';
        end
    end

    function setControlsEnabled(enabled)
        str = 'off';
        if enabled, str = 'on'; end
        btnRunSingle.Enable = str;
        btnRunSweep.Enable = str;
        sourceDropdown.Enable = str;
        pcmDropdown.Enable = str;
        snrSlider.Enable = str;
        browseButton.Enable = str;
        pathField.Enable = enabled && strcmp(sourceDropdown.Value, 'wav');
    end
end
