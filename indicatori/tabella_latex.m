function tabella_latex(fid, didascalia, etichetta, nomeRighe, righe, gruppi, colonne, M, D, cifre, verso, confronto)
% TABELLA_LATEX  Scrive una tabella LaTeX con colonne raggruppate.
%
%   tabella_latex(fid, didascalia, etichetta, nomeRighe, righe, gruppi, ...
%                 colonne, M, D, cifre, verso, confronto)
%
%   fid         file aperto con fopen(..., 'w')
%   didascalia  testo della \caption;  etichetta  testo della \label
%   nomeRighe   intestazione della prima colonna
%   righe, gruppi, colonne   come in tabella_gruppi.m (testo LaTeX)
%   M           valori, array R x G x K (NaN/Inf = '--')
%   D           deviazioni standard, stesso formato di M, oppure []: se
%               presenti vanno in una seconda riga, tra parentesi
%   cifre       1 x K: cifre decimali di ogni colonna
%   verso       1 x K: +1 se il valore piu' alto e' il migliore, -1 se lo
%               e' il piu' basso, 0 se non si evidenzia nulla
%   confronto   'gruppi': il migliore si cerca tra i gruppi della stessa
%               riga (righe = scali, gruppi = metodi);
%               'righe' : il migliore si cerca tra le righe dello stesso
%               gruppo (righe = metodi, gruppi = scali)
%
%   Resa della Tabella 6 di Khalili-Fard et al. (2024): filetti di
%   booktabs, nome del gruppo sopra le sue colonne, migliore valore in
%   grassetto (confrontando i valori arrotondati come appaiono). Virgola
%   decimale, come nel testo della tesi. Carattere \small e colonne
%   ravvicinate; se la tabella e' ancora piu' larga del testo viene ridotta
%   (\resizebox). Servono i pacchetti booktabs e graphicx.

    if ~any(strcmp(confronto, {'gruppi', 'righe'}))
        error('confronto deve essere ''gruppi'' oppure ''righe'' (ricevuto: %s).', confronto);
    end
    R = numel(righe);  G = numel(gruppi);  K = numel(colonne);

    % valori in grassetto (confronto sui valori arrotondati come stampati)
    Mr = M;
    Mr(~isfinite(Mr)) = NaN;
    for k = 1:K
        Mk = round(Mr(:, :, k), cifre(k));
        Mk(Mk == 0) = 0;                       % evita -0
        Mr(:, :, k) = Mk;
    end
    grassetto = false(R, G, K);
    for k = 1:K
        if verso(k) == 0, continue; end
        if strcmp(confronto, 'gruppi')
            for r = 1:R
                v = Mr(r, :, k);
                if nnz(isfinite(v)) < 2, continue; end
                grassetto(r, :, k) = v == ottimo(v, verso(k));
            end
        else
            for g = 1:G
                v = Mr(:, g, k);
                if nnz(isfinite(v)) < 2, continue; end
                grassetto(:, g, k) = v == ottimo(v, verso(k));
            end
        end
    end

    scrivi(fid, '\begin{table}[htbp]');
    scrivi(fid, '\centering');
    scrivi(fid, '\small\setlength{\tabcolsep}{4pt}');
    scrivi(fid, ['\caption{' didascalia '}\label{' etichetta '}']);
    scrivi(fid, '\resizebox{\ifdim\width>\textwidth\textwidth\else\width\fi}{!}{%');
    scrivi(fid, ['\begin{tabular}{l' repmat('c', 1, G * K) '}']);
    scrivi(fid, '\toprule');
    riga = '';  filetti = '';
    for g = 1:G
        riga = [riga sprintf(' & \\multicolumn{%d}{c}{%s}', K, gruppi{g})]; %#ok<AGROW>
        filetti = [filetti sprintf('\\cmidrule(lr){%d-%d}', 2 + (g - 1) * K, 1 + g * K)]; %#ok<AGROW>
    end
    scrivi(fid, [riga ' \\']);
    scrivi(fid, filetti);
    scrivi(fid, [nomeRighe repmat(sprintf(' & %s', colonne{:}), 1, G) ' \\']);
    scrivi(fid, '\midrule');
    for r = 1:R
        riga = righe{r};
        for g = 1:G
            for k = 1:K
                s = numero(M(r, g, k), cifre(k), grassetto(r, g, k));
                riga = [riga ' & ' s]; %#ok<AGROW>
            end
        end
        scrivi(fid, [riga ' \\']);
        if ~isempty(D)
            riga = '';
            for g = 1:G
                for k = 1:K
                    if ~isfinite(D(r, g, k)), s = '';
                    else, s = ['(' numero(D(r, g, k), cifre(k), false) ')']; end
                    riga = [riga ' & ' s]; %#ok<AGROW>
                end
            end
            scrivi(fid, [riga ' \\']);
            if r < R, scrivi(fid, '\addlinespace[3pt]'); end
        end
    end
    scrivi(fid, '\bottomrule');
    scrivi(fid, '\end{tabular}%');
    scrivi(fid, '}');
    scrivi(fid, '\end{table}');
    scrivi(fid, '');
end

% -------------------------------------------------------------------------
function scrivi(fid, testo)
    fprintf(fid, '%s\n', testo);
end

function v = ottimo(v, verso)
    if verso > 0, v = max(v); else, v = min(v); end
end

function s = numero(x, cifre, inGrassetto)
% numero con la virgola decimale (senza -0); NaN/Inf -> '--'; gestisce il grassetto
    if ~isfinite(x), s = '--'; return; end
    xr = round(x, cifre);
    if xr == 0, xr = 0; end
    s = sprintf(sprintf('%%.%df', cifre), xr);
    s = strrep(s, '.', ',');
    neg = strcmp(s(1), '-');
    if neg, corpo = s(2:end); else, corpo = s; end
    if inGrassetto
        if neg, s = ['$\mathbf{-}$\textbf{' corpo '}'];
        else,   s = ['\textbf{' corpo '}']; end
    else
        if neg, s = ['$-$' corpo];
        else,   s = corpo; end
    end
end