"""Repair short vertical discontinuities without changing the surveyed climb."""
import numpy as np
from scipy.ndimage import gaussian_filter1d, maximum_filter1d, median_filter

def profile(source):
    y=gaussian_filter1d(source,1.6,mode="nearest")
    grade=np.gradient(gaussian_filter1d(y,4))
    # A short reverse ramp or a sudden grade break against the local slope
    # is suspect. Do not flatten long cols or change either timing gate.
    trend=median_filter(grade,101)
    outlier=(abs(grade-trend)>.085) | (abs(grade)>.17)
    outlier[:160]=False
    outlier[-160:]=False
    weight=gaussian_filter1d(maximum_filter1d(outlier.astype(float),71),10)
    weight*=np.clip((np.minimum(np.arange(len(y)),np.arange(len(y))[::-1])-150)/40,0,1)
    return y+(gaussian_filter1d(y,21)-y)*weight
