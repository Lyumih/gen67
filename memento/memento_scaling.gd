class_name MementoScaling
extends RefCounted
## Масштабирование силы мода по Lm. Портировано с gen-sp/memento/modScaling.ts.
## effective = base * (1 + lm / 100)   (scaleMode на силу влияния пока не влияет)


static func scale_mod_value(base: float, lm: int, _scale_mode: String = "percent") -> float:
	return base * (1.0 + float(lm) / 100.0)
