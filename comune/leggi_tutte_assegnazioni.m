function A = leggi_tutte_assegnazioni(fileExcel)
% LEGGI_TUTTE_ASSEGNAZIONI  Assegnazioni di tutte le soluzioni di un file dei risultati.
%
%   A = leggi_tutte_assegnazioni(fileExcel)
%
%   Legge il foglio 'Tutte le assegnazioni' scritto da mostra_risultati.m
%   (una riga per coppia di voli; colonne ID, Volo arrivo, Volo partenza,
%   Sol 1, Sol 2, ...). Excel ammette al massimo 16384 colonne, quindi con
%   piu' di 16000 soluzioni mostra_risultati continua nei fogli
%   'Tutte le assegnazioni (2)', 'Tutte le assegnazioni (3)', ..., ognuno
%   con le stesse tre colonne iniziali. Qui i fogli vengono rimessi insieme:
%   A ha sempre la forma di un unico foglio,
%       A(1, :)       intestazioni  {'ID', 'Volo arrivo', 'Volo partenza', 'Sol 1', ...}
%       A(2:end, 1:3) dati dei voli
%       A(2:end, 4:end) stand assegnati, una colonna per soluzione
%   I file con un solo foglio (prodotti prima di questa versione, o con
%   meno di 16000 soluzioni) si leggono esattamente come prima.

    base = 'Tutte le assegnazioni';
    fogli = cellstr(sheetnames(fileExcel));
    if ~any(strcmp(fogli, base))
        error('leggi_tutte_assegnazioni:foglio', '%s non ha il foglio ''%s''.', fileExcel, base);
    end
    A = readcell(fileExcel, 'Sheet', base);
    q = 2;
    while any(strcmp(fogli, sprintf('%s (%d)', base, q)))
        B = readcell(fileExcel, 'Sheet', sprintf('%s (%d)', base, q));
        if size(B, 1) ~= size(A, 1) || ~isequal(B(2:end, 1), A(2:end, 1))
            error('leggi_tutte_assegnazioni:fogli', ...
                  '%s: il foglio ''%s (%d)'' non ha le stesse coppie di voli del primo foglio.', ...
                  fileExcel, base, q);
        end
        A = [A, B(:, 4:end)];          %#ok<AGROW>  % solo le colonne delle soluzioni
        q = q + 1;
    end
end
