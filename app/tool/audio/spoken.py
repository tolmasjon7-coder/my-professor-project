"""How to read what a text writes with numerals and abbreviations. eSpeak, and
so the voice model, says "World War roman two" for World War II and makes one
word of EEG or RAF. (The same file is recording/spoken.py on audio-packs.)

spoken(text)  the text to read: Henry IV -> Henry the fourth, EEG -> E-E-G
canon(text)   a form in which the text and what a recogniser heard are equal
"""
import re, unicodedata

CARD = ('zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen '
        'seventeen eighteen nineteen twenty').split() + ['twenty-' + x for x in
        'one two three four five six seven eight nine'.split()]
ORD = ('zeroth first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth thirteenth '
       'fourteenth fifteenth sixteenth seventeenth eighteenth nineteenth twentieth').split() + [
       'twenty-first', 'twenty-second', 'twenty-third']
KINGS = set('''Alexander Amenhotep Artaxerxes Benedict Boniface Calixtus Catherine Charles Claudius Clement Clovis
Constantine Cyrus Darius Demetrius Edmund Edward Elizabeth Ethelred Farouk Faruk Ferdinand Ford Francis Frederick George
Gregory Gustavus Hammerstein Harold Henry Innocent Isabella Ivan James Jeroboam John Josef Joseph Justinian Kamehameha
Leo Louis Makarios Martin Mary Mithridates Montezuma Napoleon Nebuchadnezzar Nebuchadrezzar Nicholas Nicomedes Olaf Olav
Osman Othman Otho Otto Paul Pepin Peter Philip Pius Ptolemy Rameses Ramesses Ramses Richard Robert Seleucus Shapur Sixtus
Sylvester Theodosius Urban Emanuel Vlad Wilhelm William Xerxes Carl'''.split())
COUNTED = set('''war ww salt vatican type phase chapter article angiotensin factor bowl saturn part book year volume act
stage class gravida jumada rabi anacin title section hsv hiv level psalm'''.split())
BOOKS = 'Chronicles Corinthians Esdras John Kings Maccabees Peter Samuel Thessalonians Timothy'.split()
# abbreviations that are said as words; the others are said letter by letter
WORDS = set('''NATO NASA AIDS RAM ROM SALT SWAT OPEC ALGOL MIDI LISP PET CERN OSHA WAC CAT SEAL ASEAN PIN FEMA NOAA
ENIAC BASIC PAC ANOVA GABA AMEX COBOL DARPA ARDA SHAPE CORE WASP SIDS LAN WAN SAM RISC CISC UNIX ASCII DOS REM LEM CAD
GAAP FICA AWOL WIMP NAFTA ELISA SARS RICO NIST SCID LIFO FIFO ASALA LASIK LASEK NIMBY HUD ELINT GIGO SCSI ZIP WATS NAND
NOR JEM FET EPROM FARC GUI DAT DIP AND OR NOT NO IN LOVE BOLD WAVE ACE ETA COX MIPS NICU ICAO VAT REIT GATT OLED MPEG
NSAID FISA IELTS MOMA UNO'''.split())
RESPELL = {'FICA': 'Fyka', 'GIGO': 'guy-go', 'LIFO': 'life-oh', 'FIFO': 'fife-oh', 'REIT': 'reet', 'SCID': 'skid',
           'GAAP': 'gap', 'FISA': 'fie-za', 'IELTS': 'eye-elts'}
VALUE = {}
CARD += [t if u == 'zero' else f'{t}-{u}' for t in ('thirty', 'forty') for u in CARD[:10]]
for n in range(1, 50):
    s, m = '', n
    for v, r in ((40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I')):
        while m >= v:
            s += r; m -= v
    VALUE[s] = n
_NUM = r'(?:(?:XL|X{0,3})(?:IX|IV|V?I{0,3}))'


NOT_NUMERALS = {'xi', 'i', 'v', 'x'}  # the Greek letter; single letters


def numerals(t):
    if t.upper() in VALUE and t.islower() and t not in NOT_NUMERALS:
        return CARD[VALUE[t.upper()]]          # the entry "xiv"
    # page xxiv, xvi pages
    t = re.sub(r'\b(page )([ivx]{2,})\b', lambda m: m[1] + CARD[VALUE[m[2].upper()]], t)
    t = re.sub(r'\b([ivx]{2,})(?= (?:preliminary )?pages\b)', lambda m: CARD[VALUE[m[1].upper()]], t)
    t = re.sub(r'\bletter xi\b', 'letter zye', t)
    if re.search(r'Roman (?:numeral|way)|Roman helmet', t):
        return re.sub(r'\b[IVX]{2,}\b', lambda m: '-'.join(m[0]), t)
    t = re.sub(r'\b(I{1,3}) (?=(?:%s)\b)' % '|'.join(BOOKS),
               lambda m: ORD[len(m[1])].capitalize() + ' ', t)

    def one(m):
        w, sep, r = m[1], m[2], m[3].upper()
        if m[3].islower() and (w.lower() not in COUNTED or r == 'I'):
            return m[0]
        n = VALUE.get(r)
        if not n:
            return m[0]
        if w in KINGS and sep == ' ' and n < len(ORD):
            return f'{w} the {ORD[n]}'
        if w.lower() in COUNTED and n < len(CARD):
            return f'{w} {CARD[n]}'
        return m[0]
    t = t.replace('iron(III)', 'iron three').replace('written as XX', 'written as X-X')
    # a clock face, a floor, a page number
    t = re.sub(r'\b(to|at|marked|page was) ([IVX]{2,}|V|X)\b(?=[ ,.])',
               lambda m: f'{m[1]} {CARD[VALUE[m[2]]]}' if VALUE.get(m[2], 99) < len(CARD) and
               re.search('hand|floor|page', t) else m[0], t)
    return re.sub(r"\b([A-Za-z]+)([ -])(?=[IVXivx])(%s)(?![\w.]*\w)" % f'{_NUM}|{_NUM.lower()}', one, t)


def abbreviations(t, already=lambda w: False):
    """[already] says which are read letter by letter anyway."""
    def one(m):
        w = m[0]
        if w in RESPELL:
            return RESPELL[w]
        if w in WORDS or w in VALUE or already(w):
            return w
        # a lone A in the middle would be read as the article
        return '-'.join('Eigh' if c == 'A' else c for c in w)
    return re.sub(r'(?<![\w.&/])[A-Z]{2,5}(?!\w)', one, t)


def spoken(t, already=lambda w: False):
    return abbreviations(numerals(t), already)


def number(n):
    """0..999,999 in words."""
    if n < 20:
        return CARD[n]
    if n < 100:
        t = 'twenty thirty forty fifty sixty seventy eighty ninety'.split()[n // 10 - 2]
        return t + (f'-{CARD[n % 10]}' if n % 10 else '')
    if n < 1000:
        return f'{CARD[n // 100]} hundred' + (f' {number(n % 100)}' if n % 100 else '')
    return f'{number(n // 1000)} thousand' + (f' {number(n % 1000)}' if n % 1000 else '')


def ordinal(n):
    w = number(n); head, last = re.match(r'(.*?)([a-z]+)$', w).groups()
    if last in CARD[:20]:
        last = ORD[CARD.index(last)]
    else:
        last = last[:-1] + 'ieth' if last.endswith('y') else last + 'th'
    return head + last


def canon(t):
    t = t.replace('’', "'")
    t = numerals(unicodedata.normalize('NFKD', t).encode('ascii', 'ignore').decode()
                 if not t.isascii() else t)
    for a, b in RESPELL.items():
        t = re.sub(rf'\b{re.escape(b)}\b', a, t, flags=re.I)
    t = re.sub(r'(?<=\d),(?=\d{3}\b)', '', t)
    t = re.sub(r'\b(\d{1,6})(?:st|nd|rd|th)\b', lambda m: ordinal(int(m[1])), t)
    t = re.sub(r'(?<![.\d])\b(\d{1,6})\b(?!\.\d)', lambda m: number(int(m[1])), t)
    t = re.sub(r'\bEigh\b', 'A', t)
    # E-E-G, E.E.G. and E E G are all EEG
    return re.sub(r'\b[A-Z](?:[-. ]{1,2}[A-Z]\b)+\.?', lambda m: re.sub(r'[^A-Z]', '', m[0]), t)
