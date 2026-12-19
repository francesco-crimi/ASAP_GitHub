function C = tabella_gruppi(nomeRighe, righe, gruppi, colonne, M, D)
% TABELLA_GRUPPI  Tabella con colonne raggruppate, da scrivere su Excel.
%
%   C = tabella_gruppi(nomeRighe, righe, gruppi, colonne, M)
%   C = tabella_gruppi(nomeRighe, righe, gruppi, colonne, M, D)
%
%   nomeRighe  intestazione della prima colonna (es. 'Scalo')
%   righe      nomi delle R righe
%   gruppi     nomi dei G gruppi di colonne (es. i metodi)
%   colonne    nomi delle K colonne di ogni gruppo (es. gli indicatori)
%   M          valori, array R x G x K (NaN/Inf = cella vuota)
%   D          (facoltativo) deviazioni standard, stesso formato di M:
%              se presente, aggiunge una riga numerica sotto ogni voce
%   C          cell array per writecell: (2 + R) x (1 + G*K) senza D,
%              oppure (2 + 2*R) x (1 + G*K) con D
%
%   Struttura della Tabella 6 di Khalili-Fard et al. (2024): la prima riga
%   porta il nome del gruppo sopra la sua prima colonna, la seconda i nomi
%   delle colonne ripetuti per ogni gruppo, poi una riga (o due con D) per
%   elemento.

conD = nargin >= 6 && ~isempty(D);
R = numel(righe);  G = numel(gruppi);  K = numel(colonne);
passo = 1 + double(conD);
C = cell(2 + passo * R, 1 + G * K);
C{2, 1} = nomeRighe;
for r = 1:R
    r0 = 2 + (r - 1) * passo + 1;
    C{r0, 1} = righe{r};
    if conD, C{r0 + 1, 1} = '(dev. st.)'; end
end
for g = 1:G
    c0 = 1 + (g - 1) * K;
    C{1, c0 + 1} = gruppi{g};
    C(2, c0 + (1:K)) = colonne;
    for r = 1:R
        r0 = 2 + (r - 1) * passo + 1;
        for k = 1:K
            if isfinite(M(r, g, k)), C{r0, c0 + k} = M(r, g, k); end
            if conD && isfinite(D(r, g, k)), C{r0 + 1, c0 + k} = D(r, g, k); end
        end
    end
end
end