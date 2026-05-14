# -*- coding: utf-8 -*-
"""




"""

###############################################################################
# Imports
###############################################################################


from decimal import Decimal
import math
import mpmath


###############################################################################
# Constants
###############################################################################

mpmath.mp.dps = 50
PHI = mpmath.phi

###############################################################################
# Script
###############################################################################

# PHI^-1
xn1 = mpmath.power(PHI, -1)
print("PHI^-1")
mpmath.nprint(xn1, n = 50)
print()

# PHI^-2
xn2 = mpmath.power(PHI,-2)
print("PHI^-2")
mpmath.nprint(xn2, n = 50)
print()

# PHI^-3
xn3 = mpmath.power(PHI, -3)
print("PHI^-3")
mpmath.nprint(xn3, n = 50)
print()

# PHI^-3.5
xn35 = mpmath.power(PHI, -3.5)
print("PHI^-3.5")
mpmath.nprint(xn35, n = 50)
print()

# PHI^-4
xn4 = mpmath.power(PHI, -4)
print("PHI^-4")
mpmath.nprint(xn4, n = 50)
print()

# PHI^-5
xn5 = mpmath.power(PHI, -5)
print("PHI^-5")
mpmath.nprint(xn5, n = 50)
print()

# PHI^2
xp2 = mpmath.power(PHI, 2)
print("PHI^2")
mpmath.nprint(xp2, n = 50)
print()

# (PHI^-2)^(PHI^2)
xn2p2 = mpmath.power(xn2, xp2)
print("(PHI^-2)^(PHI^2)")
mpmath.nprint(xn2p2, n = 50)
print()

# PHI^PHI
xphi = mpmath.power(PHI, PHI)
print("PHI^PHI")
mpmath.nprint(xphi, n = 50)
print()

# PHI*(10^-1)
x10n1 = PHI * mpmath.power(10, -1)
print("PHI*(10^-1)")
mpmath.nprint(x10n1, n = 50)
print()

# PHI*(10^8)
x10p8 = PHI * mpmath.power(10, 8)
print("PHI*(10^8)")
mpmath.nprint(x10p8, n = 50)
print()

# 11525 / 99999 / 1000
y = mpmath.fdiv(mpmath.fdiv(11525, 99999), 1000)
print("11525 / 99999 / 1000")
mpmath.nprint(y, n = 50)
print()

