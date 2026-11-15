Fait une fonction lisp qui manipule le buffer courant :
* remplace les lignes commençant par '** TODO ' suivant le ou les mail(s) à la fin si
** fabien.prestavoine@stago.com
remplace TODO en next et efface le mail
** fabien.prestavoine@gmail.com ou fabien.p2027@gmail.com :
remplace TODO en next et efface le mail
* Efface les lignes avec le patern
    "C1 - General",
    "Bonjour",
    "Merci",
    "Fabien Prestavoine",
    "Directeur Opérationnel R&D Applications Logicielles",
    "125 Avenue Louis Roche",
    "Fabien\.prestavoine@stago\.com",
    "www\.stago\.fr",
    "^Avant d'imprimer",
    "^Always think ",
    "^De",
    "^Envoyé",
    "^À",
    "^Cc",
    "^Objet",
    "^From",
    "^Sent",
    "^Subject",
    "^Cordialement",
    "^<.*@.*>",
