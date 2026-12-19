function [Fn, F, fonte] = leggi_frontiera(fileExcel)
% LEGGI_FRONTIERA  Legge una frontiera salvata dai codici ASAP.
%
%   [Fn, F]        = leggi_frontiera(fileExcel)
%   [Fn, F, fonte] = leggi_frontiera(fileExcel)
%
%   fileExcel  file dei risultati di qualsiasi metodo
%              (Risultati_NSGA2_<scalo>[_seme<k>].xlsx, Risultati_MOEAD_...,
%              Risultati_SMSEMOA_..., Risultati_Chebyshev_...,
%              Risultati_EpsVincoli_...)
%
%   Fn     obiettivi normalizzati (0 = ideale, 1 = anti-ideale), tutti da minimizzare
%   F      obiettivi con il segno naturale (f6 da massimizzare)
%   fonte  'mat' oppure 'xlsx': il file da cui sono stati letti i dati
%
%   DA DOVE SI LEGGE. mostra_risultati.m salva le stesse soluzioni in due
%   file: l'Excel e <nome senza .xlsx>_soluzioni.mat (variabili Fnorm e
%   Fnat, identiche ai fogli 'Frontiera normalizzata' e 'Frontiera').
%   Il .mat si carica in meno di un secondo, mentre un Excel di Roma (fino a
%   50 MB) richiede decine di secondi: per questo si legge il .mat quando
%   c'e' ed e' della stessa esecuzione dell'Excel, altrimenti l'Excel.
%   "Stessa esecuzione": il .mat non e' piu' vecchio dell'Excel di oltre
%   un'ora (le versioni precedenti di mostra_risultati scrivevano il .mat
%   subito dopo l'Excel, quella attuale subito prima). Un .mat rimasto da
%   un'esecuzione precedente, piu' vecchio, viene quindi ignorato, con un
%   avviso.

    [cartella, base] = fileparts(fileExcel);
    fileMat = fullfile(cartella, [base '_soluzioni.mat']);
    usaMat = false;
    if exist(fileMat, 'file') == 2
        dM = dir(fileMat);
        dX = dir(fileExcel);
        if isempty(dX) || dX.datenum - dM.datenum <= 1 / 24      % al piu' un'ora
            usaMat = true;
        else
            warning('leggi_frontiera:matVecchio', ...
                    '%s e'' piu'' vecchio di %s: si legge l''Excel.', fileMat, fileExcel);
        end
    end

    if usaMat
        if nargout > 1
            S = load(fileMat, 'Fnorm', 'Fnat');
            F = S.Fnat;
        else
            S = load(fileMat, 'Fnorm');               % solo la variabile che serve
        end
        Fn = S.Fnorm;
        fonte = 'mat';
        return;
    end

    Fn = readmatrix(fileExcel, 'Sheet', 'Frontiera normalizzata');
    Fn = Fn(:, 2:end);                          % via la colonna "Soluzione"
    Fn = Fn(all(~isnan(Fn), 2), :);             % via le eventuali righe vuote
    if nargout > 1
        F = readmatrix(fileExcel, 'Sheet', 'Frontiera');
        F = F(:, 2:end);  F = F(all(~isnan(F), 2), :);
    end
    fonte = 'xlsx';
end
