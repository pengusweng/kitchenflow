import {
  BadRequestException,
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import type { Request } from 'express';
import type { Observable } from 'rxjs';

// Shown to the validator only; the controller replaces it with the stored key.
export const PENDING_UPLOAD_URL = 'https://upload.pending/photo.jpg';

/**
 * Multipart bodies carry only strings, so the nested catalog payload is sent as
 * JSON in a `data` field. Runs after FileInterceptor and before validation.
 * JSON requests pass through untouched.
 */
@Injectable()
export class MenuCatalogMultipartInterceptor implements NestInterceptor {
  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const request = context.switchToHttp().getRequest<Request>();
    const body = request.body as Record<string, unknown> | undefined;

    if (request.is('multipart/form-data')) {
      let parsed: Record<string, unknown> = {};
      if (typeof body?.data === 'string') {
        try {
          parsed = JSON.parse(body.data) as Record<string, unknown>;
        } catch {
          throw new BadRequestException('data must be valid JSON');
        }
      }
      const hasFile = Boolean((request as { file?: unknown }).file);
      const item = parsed.menu_item as Record<string, unknown> | undefined;
      if (hasFile && item && typeof item === 'object' && !item.img_url) {
        item.img_url = PENDING_UPLOAD_URL;
      }
      request.body = parsed;
    }

    return next.handle();
  }
}
