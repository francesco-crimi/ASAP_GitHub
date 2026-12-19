function ris = esegui_SMSEMOA(aeroporto, seme, opz)
% ESEGUI_SMSEMOA  Esecuzione completa di SMS-EMOA su uno scalo (versione funzione del main).
%
%   ris = esegui_SMSEMOA(aeroporto)
%   ris = esegui_SMSEMOA(aeroporto, seme)
%   ris = esegui_SMSEMOA(aeroporto, seme, opz)
%
%   aeroporto  'Trapani' | 'Catania' | 'Roma'
%   seme       seme del generatore casuale (predefinito 1)
%   opz        (facoltativo) struct con:
%                fileUscita  file Excel dei risultati (predefinito
%                            risultati/Risultati_SMSEMOA_<Scalo>.xlsx)
%                grafici     vero = disegna e salva le figure (predefinito vero)
%
%   ris        risultato di sms_emoa.m, con in piu' ris.tempo e ris.info
%
%   Selezione basata sul contributo esclusivo all'ipervolume. Figure:
%   SMSEMOA_fig_archivio_<Scalo>.png e SMSEMOA_fig_frontiera_<Scalo>.png.
%
%   ATTENZIONE AI TEMPI: a ogni iterazione servono contributi esatti
%   all'ipervolume; con 7 obiettivi il calcolo e' molto piu' lento di NSGA-II.

    if nargin < 2 || isempty(seme), seme = 1; end
    if nargin < 3 || isempty(opz),  opz = struct(); end
    radice = fileparts(fileparts(mfilename('fullpath')));      % cartella principale
    addpath(fullfile(radice, 'comune'));
    cartDati = fullfile(radice, 'dati');
    cartRis  = fullfile(radice, 'risultati');
    if ~exist(cartRis, 'dir'), mkdir(cartRis); end

    %% 1) Parametri dell'algoritmo -----------------------------------------
    par = struct();
    par.seme        = seme;   % seme del generatore casuale
    par.pc          = 0.90;   % probabilita' di ricombinazione
    par.pm          = [];     % probabilita' di mutazione per volo ([] = 2/m)
    par.r           = 1.1;    % punto di riferimento (obiettivi normalizzati)
    % par.maxArchivio = 2000; % (facoltativo) dimensione massima dell'archivio
    %                         % esterno; commentato = nessun limite
    par.stampaOgni  = 10;     % stampa a video ogni tot generazioni
    % Popolazione N e "generazioni" (iterazioni = maxGen * N): gli stessi
    % valori di NSGA-II, cioe' lo stesso numero di soluzioni valutate.
    switch lower(aeroporto)
        case 'trapani',  par.N = 100;  par.maxGen = 300;
        case 'catania',  par.N = 100;  par.maxGen = 300;
        case 'roma',     par.N = 100;  par.maxGen = 300;
        otherwise, error('Scalo non riconosciuto: %s', aeroporto);
    end

    %% 2) Lettura dei dati e costruzione del modello -----------------------
    nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];
    fileExcel = fullfile(cartDati, [nomeScalo '_ASAP.xlsx']);
    if ~isfield(opz, 'fileUscita'), opz.fileUscita = fullfile(cartRis, ['Risultati_SMSEMOA_' nomeScalo '.xlsx']); end
    if ~isfield(opz, 'grafici'),    opz.grafici = true; end
    fprintf('Istanza usata: %s\n', fileExcel);
    ist = carica_istanza(fileExcel);
    mdl = costruisci_modello(ist);          % legge anche ideale e anti-ideale
    par.rif = mdl.rif;
    fprintf('Scalo: %s  |  m = %d coppie di voli, n = %d stand | seme %d\n', nomeScalo, mdl.m, mdl.n, par.seme);

    %% 3) Esecuzione di SMS-EMOA -----------------------------------------------
    t0 = tic;
    ris = sms_emoa(mdl, par);
    ris.tempo = toc(t0);
    fprintf('\nTempo di calcolo: %.1f s\n', ris.tempo);

    %% 4) Controllo indipendente dei vincoli ----------------------------------
    % controlla_vincoli(ist, ris);

    %% 5) Risultati -------------------------------------------------------------
    ris.info = struct('algoritmo', 'SMS-EMOA', 'scalo', nomeScalo, 'seme', par.seme, ...
                      'N', par.N, 'generazioni', par.maxGen, ...
                      'valutazioni', ris.nValutazioni, 'tempo', round(ris.tempo, 1));
    mostra_risultati(ist, mdl, ris, opz.fileUscita, opz.grafici, par.rif, 'SMSEMOA_', ris.info);
end
