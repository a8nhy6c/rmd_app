import sys
import pikepdf
from pikepdf import Name


def strip_object_metadata(pdf_object, already_seen):
    object_identity = id(pdf_object)
    if object_identity in already_seen:
        return
    already_seen.add(object_identity)

    if isinstance(pdf_object, pikepdf.Dictionary):
        for unwanted_key in (Name.Metadata, Name.PieceInfo):
            if unwanted_key in pdf_object:
                del pdf_object[unwanted_key]
        for child_key in list(pdf_object.keys()):
            try:
                strip_object_metadata(pdf_object[child_key], already_seen)
            except Exception:
                continue
    elif isinstance(pdf_object, pikepdf.Array):
        for child_object in pdf_object:
            strip_object_metadata(child_object, already_seen)


def clean(input_path, output_path):
    with pikepdf.open(input_path) as pdf:
        try:
            del pdf.Root.Metadata
        except (AttributeError, KeyError):
            pass
        try:
            del pdf.trailer.Info
        except (AttributeError, KeyError):
            pass

        already_seen = set()
        strip_object_metadata(pdf.Root, already_seen)
        for page in pdf.pages:
            if Name.Metadata in page:
                del page[Name.Metadata]
            if Name.PieceInfo in page:
                del page[Name.PieceInfo]

        pdf.save(output_path, linearize=True, deterministic_id=True)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.stderr.write("usage: pdf_clean.py <input> <output>\n")
        sys.exit(2)
    clean(sys.argv[1], sys.argv[2])

# pdf_clean.py performs the deep metadata removal for PDF files using pikepdf.
#
# ExifTool alone leaves a recoverable incremental update tail, and clearing only
# the document Info dictionary and the root XMP stream (what simpler tools do)
# misses per object and per page metadata. This script recurses over every
# object reachable from the document root, deleting any /Metadata and /PieceInfo
# entries it finds, empties the XMP document metadata, then saves with
# linearize=True so the whole file is rewritten as a single clean revision with
# no recoverable history. The Swift engine still runs qpdf and exiftool passes
# around this for defense in depth.
