function esegui_semi(algoritmo, aeroporto, semi)
% ESEGUI_SEMI  Esecuzioni ripetute di un algoritmo evolutivo con semi diversi.
%
%   esegui_semi(algoritmo, aeroporto)
%   esegui_semi(algoritmo, aeroporto, semi)
%
%   algoritmo  'NSGA2' | 'MOEAD' | 'SMSEMOA'
%   aeroporto  'Trapani' | 'Catania' | 'Roma'
%   semi       vettore dei semi (predefinito 1:10)
%
%   Per ogni seme k esegue l'algoritmo con i parametri predefiniti
%   (esegui_NSGA2.m, esegui_MOEAD.m, esegui_SMSEMOA.m) e salva in
%   risultati/ il file Risultati_<Alg>_<Scalo>_seme<k>.xlsx (fogli
%   Frontiera, Frontiera normalizzata, Assegnazioni, Info). Le figure non
%   vengono disegnate. Gli indicatori (media e deviazione standard sui
%   semi) si calcolano poi con indicatori/main_indicatori_evolutivi.m.
%
%   Esempio:  esegui_semi('NSGA2', 'Trapani', 1:10)
%
%   ATTENZIONE AI TEMPI: ogni seme e' un'esecuzione completa. Su Catania e
%   Roma, e con SMS-EMOA, dieci semi possono richiedere molte ore.

    if nargin < 3 || isempty(semi), semi = 1:10; end
    radice = fileparts(mfilename('fullpath'));
    addpath(fullfile(radice, 'comune'), fullfile(radice, 'nsga2'), ...
        fullfile(radice, 'moead'), fullfile(radice, 'smsemoa'));
    cartRis = fullfile(radice, 'risultati');
    if ~exist(cartRis, 'dir'), mkdir(cartRis); end

    switch upper(algoritmo)
        case 'NSGA2',   esegui = @esegui_NSGA2;
        case 'MOEAD',   esegui = @esegui_MOEAD;
        case 'SMSEMOA', esegui = @esegui_SMSEMOA;
        otherwise, error('Algoritmo non riconosciuto: %s', algoritmo);
    end
    nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];

    tempi = zeros(numel(semi), 1);  nSol = zeros(numel(semi), 1);
    for j = 1:numel(semi)
        k = semi(j);
        fprintf('\n===== %s, %s, seme %d (%d di %d) =====\n', upper(algoritmo), nomeScalo, k, j, numel(semi));
        opz = struct('fileUscita', fullfile(cartRis, sprintf('Risultati_%s_%s_seme%d.xlsx', ...
                     upper(algoritmo), nomeScalo, k)), 'grafici', false);
        ris = esegui(nomeScalo, k, opz);
        tempi(j) = ris.tempo;  nSol(j) = size(ris.F, 1);
    end

    fprintf('\nRiepilogo %s, %s\n', upper(algoritmo), nomeScalo);
    fprintf('%6s %12s %10s\n', 'seme', 'soluzioni', 'tempo (s)');
    for j = 1:numel(semi), fprintf('%6d %12d %10.1f\n', semi(j), nSol(j), tempi(j)); end
end
