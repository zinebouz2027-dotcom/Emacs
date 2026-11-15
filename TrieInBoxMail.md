Fait une fonction lisp qui manipule le buffer courant :
* remplace les lignes commençant par '** TODO ' suivant le ou les mail(s) à la fin si
** fabien.prestavoine@stago.com
remplace TODO en next et efface le mail
** fabien.prestavoine@gmail.com ou fabien.p2027@gmail.com :
remplace TODO en next et efface le mail
* Efface les lignes avec le patern
    r"C1 - General",
    r"Bonjour",
    r"Merci",
    r"Fabien Prestavoine",
    r"Directeur Opérationnel R&D Applications Logicielles",
    r"125 Avenue Louis Roche",
    r"Fabien\.prestavoine@stago\.com",
    r"www\.stago\.fr",
    r"^Avant d'imprimer",
    r"^Always think ",
    r"^De",
    r"^Envoyé",
    r"^À",
    r"^Cc",
    r"^Objet",
    r"^From",
    r"^Sent",
    r"^Subject",
    r"^Cordialement",
    r"^<.*@.*>",
