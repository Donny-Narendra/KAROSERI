-- Fix operating_expenses_category_id_fkey agar merujuk ke public.expense_categories(id)
-- (menyelaraskan dengan tabel master fitur Kelola Kategori OPEX)

-- 1. Lepas constraint FK lama terlebih dahulu agar proses UPDATE ke UUID expense_categories tidak ditolak
ALTER TABLE public.operating_expenses
DROP CONSTRAINT IF EXISTS operating_expenses_category_id_fkey;

-- 2. Pastikan kolom category_id mengizinkan NULL agar kompatibel dengan ON DELETE SET NULL
ALTER TABLE public.operating_expenses
ALTER COLUMN category_id DROP NOT NULL;

-- 3. Selaraskan category_id transaksi lama ke UUID yang sesuai di public.expense_categories
DO $$
BEGIN
  -- Jalur A: Cocokkan lewat tabel lama operating_expense_categories jika masih ada
  IF EXISTS (
    SELECT 1
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_name = 'operating_expense_categories'
  ) THEN
    UPDATE public.operating_expenses oe
    SET category_id = ec.id
    FROM public.operating_expense_categories oec
    JOIN public.expense_categories ec
      ON LOWER(TRIM(ec.name)) = LOWER(TRIM(oec.name))
    WHERE oe.category_id = oec.id;
  END IF;

  -- Jalur B: Cocokkan lewat kolom category_name jika tersedia pada operating_expenses
  IF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'operating_expenses'
      AND column_name = 'category_name'
  ) THEN
    UPDATE public.operating_expenses oe
    SET category_id = ec.id
    FROM public.expense_categories ec
    WHERE LOWER(TRIM(oe.category_name)) = LOWER(TRIM(ec.name))
      AND (
        oe.category_id IS NULL
        OR oe.category_id NOT IN (SELECT id FROM public.expense_categories)
      );
  END IF;
END $$;

-- 4. Amankan baris lama yang category_id-nya tidak memiliki padanan di expense_categories
UPDATE public.operating_expenses
SET category_id = NULL
WHERE category_id IS NOT NULL
  AND category_id NOT IN (SELECT id FROM public.expense_categories);

-- 5. Pasang ulang constraint FK agar merujuk ke public.expense_categories(id)
ALTER TABLE public.operating_expenses
ADD CONSTRAINT operating_expenses_category_id_fkey
FOREIGN KEY (category_id)
REFERENCES public.expense_categories(id)
ON DELETE SET NULL;
